# ============================================================================
# Academy Framework Bootstrap
# Version: 0.1
# Safe to run multiple times
# ============================================================================

$ErrorActionPreference = "Stop"

function Ensure-Folder {
    param([string]$Path)

    if (!(Test-Path $Path)) {
        New-Item `
            -ItemType Directory `
            -Path $Path `
            -Force | Out-Null

        Write-Host "[CREATE] $Path"
    }
}

function Ensure-File {
    param(
        [string]$Path,
        [string]$Content
    )

    if (!(Test-Path $Path)) {

        $parent = Split-Path $Path -Parent

        if ($parent -and !(Test-Path $parent)) {
            New-Item `
                -ItemType Directory `
                -Path $parent `
                -Force | Out-Null
        }

        Set-Content `
            -Path $Path `
            -Encoding UTF8 `
            -Value $Content

        Write-Host "[CREATE] $Path"
    }
}

Write-Host ""
Write-Host "Academy Framework Bootstrap"
Write-Host ""

# ============================================================================
# Directories
# ============================================================================

$folders = @(

    "docs",

    "docs\architecture",
    "docs\authoring",
    "docs\getting_started",
    "docs\student_guide",

    "templates",
    "templates\academy",
    "templates\stage",
    "templates\lesson",
    "templates\project",
    "templates\capstone",

    "generators",

    "scripts",

    "examples",

    "tools",

    "tests"
)

foreach ($folder in $folders) {
    Ensure-Folder $folder
}

# ============================================================================
# Root Files
# ============================================================================

Ensure-File `
"README.md" `
@"
# Academy Framework

Academy Framework is an open-source system for building
Git-native, AI-assisted learning academies.

See:

- QUICKSTART.md
- PHILOSOPHY.md
- COURSE.md
"@

Ensure-File `
"QUICKSTART.md" `
"# Quick Start"

Ensure-File `
"PHILOSOPHY.md" `
"# Philosophy"

Ensure-File `
"COURSE.md" `
"# Course Design Guide"

Ensure-File `
"SETUP.md" `
"# Setup Guide"

Ensure-File `
"CONTRIBUTING.md" `
"# Contributing"

Ensure-File `
"ROADMAP.md" `
"# Roadmap"

Ensure-File `
"CHANGELOG.md" `
"# Changelog"

Ensure-File `
".gitignore" `
@"
.venv/
__pycache__/
*.pyc

.vscode/

site/

.idea/

*.log
"@

Ensure-File `
"LICENSE" `
@"
MIT License

Copyright (c) 2026

Permission is hereby granted, free of charge,
to any person obtaining a copy of this software
and associated documentation files.
"@

# ============================================================================
# Requirements
# ============================================================================

Ensure-File `
"requirements.txt" `
@"
mkdocs>=1.6
mkdocs-material>=9.6

click>=8.1
pyyaml>=6.0

pytest>=8.3

rich>=14.0

jinja2>=3.1
"@

Ensure-File `
"requirements-dev.txt" `
@"
-r requirements.txt

ruff>=0.9
mypy>=1.14

pytest-cov>=6.0

pre-commit>=4.1
"@

# ============================================================================
# Docs
# ============================================================================

Ensure-File `
"docs\architecture\academy_architecture.md" `
"# Academy Architecture"

Ensure-File `
"docs\authoring\creating_courses.md" `
"# Creating Courses"

Ensure-File `
"docs\getting_started\dependency_installation.md" `
"# Dependency Installation"

Ensure-File `
"docs\student_guide\journal_template.md" `
"# Journal Template"

Ensure-File `
"docs\project_status.md" `
@"
# Project Status

Current Version:

framework-v0.1

Current Focus:

Foundation Build
"@

# ============================================================================
# Template Files
# ============================================================================

Ensure-File `
"templates\stage\README.md" `
@"
# Stage Name

## Goal

Describe the stage.

## Deliverables

List deliverables.

## Completion Criteria

Define success.
"@

Ensure-File `
"templates\lesson\README.md" `
@"
# Lesson

## Learning Objectives

## Core Concepts

## Exercises

## Next Steps
"@

Ensure-File `
"templates\project\README.md" `
@"
# Project

## Goal

## Requirements

## Deliverables

## Verification
"@

# ============================================================================
# Script Placeholders
# ============================================================================

Ensure-File `
"scripts\verify_environment.py" `
"# TODO"

Ensure-File `
"scripts\academy_doctor.py" `
"# TODO"

# ============================================================================
# Tests
# ============================================================================

Ensure-File `
"tests\test_framework.py" `
"# TODO"

# ============================================================================
# Complete
# ============================================================================

Write-Host ""
Write-Host "================================================"
Write-Host " Academy Framework Bootstrapped Successfully"
Write-Host "================================================"
Write-Host ""

Write-Host "Next Steps:"
Write-Host ""
Write-Host "1. Replace placeholder markdown files"
Write-Host "2. Install requirements"
Write-Host "3. Commit repository"
Write-Host "4. Push with GitHub CLI"
Write-Host ""