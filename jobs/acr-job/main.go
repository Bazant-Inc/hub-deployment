package main

import (
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

type Repo struct {
	GitURL           string `json:"gitUrl"`
	ImageName        string `json:"imageName"`
	Tag              string `json:"tag"`
	BuildContextPath string `json:"buildContextPath"`
}

type Config struct {
	RegistryName string `json:"registryName"`
	BuildTempDir string `json:"buildTempDir"`
	Repositories []Repo `json:"repositories"`
}

const configPath = "/config/config.json"

func main() {
	log.Println("--- Starting ACR Build Job ---")

	config, err := loadConfig(configPath)
	if err != nil {
		log.Fatalf("Failed to load config: %v", err)
	}

	ghToken := os.Getenv("GH_TOKEN")
	if ghToken == "" {
		log.Fatalf("GH_TOKEN environment variable not set. Private repos will fail.")
	}

	log.Println("Logging in to Azure using managed identity...")
	if err := runCommand("az", "login", "--identity"); err != nil {
		log.Fatalf("Failed to login to Azure: %v", err)
	}

	if err := os.MkdirAll(config.BuildTempDir, 0755); err != nil {
		log.Fatalf("Failed to create build directory: %v", err)
	}
	defer os.RemoveAll(config.BuildTempDir)

	for _, repo := range config.Repositories {
		if err := processRepo(repo, config, ghToken); err != nil {
			log.Printf("ERROR: Failed to process repo %s: %v", repo.GitURL, err)
			os.Exit(1)
		}
	}

	log.Println("--- ACR Build Job Finished Successfully ---")
}

func processRepo(repo Repo, config *Config, ghToken string) error {
	log.Printf("Processing repo: %s", repo.GitURL)

	repoName := strings.TrimSuffix(filepath.Base(repo.GitURL), ".git")
	cloneDir := filepath.Join(config.BuildTempDir, repoName)

	log.Printf("Cloning into %s...", cloneDir)

	authRepoURL := repo.GitURL
	if ghToken != "" {
		u, err := url.Parse(repo.GitURL)
		if err != nil {
			return fmt.Errorf("invalid git URL: %w", err)
		}
		authRepoURL = fmt.Sprintf("%s://%s@%s%s", u.Scheme, ghToken, u.Host, u.Path)
	}

	if err := runCommand("git", "clone", authRepoURL, cloneDir); err != nil {
		return fmt.Errorf("git clone failed: %w", err)
	}

	imageFullName := fmt.Sprintf("%s:%s", repo.ImageName, repo.Tag)
	buildPath := filepath.Join(cloneDir, repo.BuildContextPath)

	log.Printf("Starting ACR build for %s from path %s", imageFullName, buildPath)
	if err := runCommand("az", "acr", "build",
		"-t", imageFullName,
		"-r", config.RegistryName,
		"--agent-pool acr-agent-pool", // TODO: from env - from terraform output
		buildPath,
	); err != nil {
		return fmt.Errorf("az acr build failed: %w", err)
	}


	log.Printf("Successfully built %s", imageFullName)
	return nil
}

func loadConfig(path string) (*Config, error) {
	jsonFile, err := os.Open(path)
	if err != nil {
		return nil, fmt.Errorf("could not open config file: %w", err)
	}
	defer jsonFile.Close()

	byteValue, _ := io.ReadAll(jsonFile)
	var config Config
	if err := json.Unmarshal(byteValue, &config); err != nil {
		return nil, fmt.Errorf("could not unmarshal config: %w", err)
	}
	return &config, nil
}

func runCommand(name string, args ...string) error {
	cmd := exec.Command(name, args...)

	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	log.Printf("Running command: %s %v", name, strings.Join(args, " "))
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("command '%s %v' failed: %w", name, strings.Join(args, " "), err)
	}
	return nil
}
