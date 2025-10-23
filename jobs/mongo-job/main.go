package main

import (
	"context"
	"fmt"
	"log"
	"os"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type StorageContainer struct {
	ContainerName string `bson:"container_name"`
	AccountName   string `bson:"account_name"`
	SASToken      string `bson:"sas_token"`
}

func (s StorageContainer) String() string {
	sasTokenString := ""
	if s.SASToken == "" {
		sasTokenString = "EMPTY"
	} else {
		sasTokenString = "SENSITIVE"
	}

	return fmt.Sprintf("{ContainerName:%s AccountName:%s SasToken:%s}", s.ContainerName, s.AccountName, sasTokenString)
}

func main() {
	uri := os.Getenv("MONGO_URI")
	if uri == "" {
		log.Fatalf("'MONGO_URI' env not set!")
	}

	log.Printf("Connecting to MongoDB at %s\n", uri)

	accountName := os.Getenv("STORAGE_ACC")
	if accountName == "" {
		log.Fatalf("'STORAGE_ACC' env not set!")
	}

	log.Printf("Storage account: %s\n", accountName)

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	client, err := mongo.Connect(options.Client().ApplyURI(uri))
	if err != nil {
		log.Fatalf("Could not connect to MongoDB: %v", err)
	}

	defer func() {
		log.Println("Closing MongoDB connection...")
		if err := client.Disconnect(context.Background()); err != nil {
			log.Printf("Error disconnecting from MongoDB: %v", err)
		}
	}()

	err = client.Ping(ctx, nil)
	if err != nil {
		log.Fatalf("Failed to ping MongoDB: %v", err)
	}

	log.Println("Connected to MongoDB")

	containersToInsert := []StorageContainer{
		{ContainerName: "tfstate", AccountName: accountName, SASToken: os.Getenv("TFSTATE_SAS")},
		{ContainerName: "spoke", AccountName: accountName, SASToken: os.Getenv("SPOKE_SAS")},
	}

	log.Printf("Inserting containers: %v\n", containersToInsert)

	collection := client.Database("config-service").Collection("storage_containers")

	for _, container := range containersToInsert {
		filter := bson.M{"container_name": container.ContainerName}

		opts := options.Replace().SetUpsert(true)

		result, err := collection.ReplaceOne(ctx, filter, container, opts)
		if err != nil {
			log.Printf("Failed to replace/insert document for container '%s': %v", container.ContainerName, err)
			continue
		}

		if result.UpsertedID != nil {
			log.Printf("Inserted container: %s", container.ContainerName)
		} else if result.ModifiedCount > 0 {
			log.Printf("Replaced container: %s", container.ContainerName)
		} else {
			log.Printf("Container '%s' was found and is identical. No changes made.", container.ContainerName)
		}
	}

	log.Println("MongoDB Job finished.")
}
