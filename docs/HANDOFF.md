# Handoff

Work in progress. This file lists what the owner has to know or do so far.

## Changes on this computer

The first Gradle build installed two packages into the shared Android SDK
(`%LOCALAPPDATA%\Android\Sdk`): NDK 28.2.13676358 and Android SDK Platform 35.
The Flutter plugins require this NDK. Automatic SDK downloads are now off for
builds that use the project's private Gradle home.

Flutter 3.50.4 and all caches are in the ignored folder `.agent/`.

## Open questions

- There is no `origin` remote, so nothing is pushed and CI has never run.
- Apple asks about encryption at upload (`ITSAppUsesNonExemptEncryption`). The
  app encrypts its database and backups. The owner has to answer this.

## Not verified

- iOS: no Mac. Never built.
- Docker is missing: `supabase test db` cannot run here.
