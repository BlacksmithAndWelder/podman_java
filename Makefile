.PHONY: all build-all clean-all help

PROJECT_DIR ?= $(shell pwd)
JAVA_TOOLS_IMAGE = java-tools
ASTROVIM_IMAGE = astrovim-java
JAVA_RUNTIME_IMAGE = java-runtime

# Variáveis para personalização do projeto
GROUP_ID ?= com.example
ARTIFACT_ID ?= my-app
PROJECT_NAME ?= my-java-project
APP_PORT ?= 8080
JAR_FILE ?= app.jar

help:
	@echo "Uso: make [target] PROJECT_DIR=/caminho/do/projeto [variáveis]"
	@echo ""
	@echo "Targets:"
	@echo "  build-all          - Construir todos containers"
	@echo "  build-tools        - Construir container de ferramentas Java"
	@echo "  build-astrovim     - Construir container do editor AstroVim"
	@echo "  build-runtime      - Construir container de runtime Java"
	@echo "  create-maven       - Criar novo projeto Maven"
	@echo "  create-gradle      - Criar novo projeto Gradle"
	@echo "  compile            - Compilar projeto"
	@echo "  test               - Executar testes"
	@echo "  package            - Gerar JAR/WAR"
	@echo "  run-app            - Executar aplicação compilada"
	@echo "  run-jar            - Executar JAR específico"
	@echo "  edit               - Abrir editor AstroVim"
	@echo "  shell-tools        - Shell interativo com ferramentas"
	@echo "  shell-runtime      - Shell interativo com runtime"
	@echo "  clean-all          - Remover todas as imagens"
	@echo ""
	@echo "Variáveis:"
	@echo "  PROJECT_DIR    - Diretório do projeto (padrão: diretório atual)"
	@echo "  GROUP_ID       - Grupo Maven (padrão: com.example)"
	@echo "  ARTIFACT_ID    - Artefato Maven (padrão: my-app)"
	@echo "  PROJECT_NAME   - Nome Gradle (padrão: my-java-project)"
	@echo "  APP_PORT       - Porta da aplicação (padrão: 8080)"
	@echo "  JAR_FILE       - Nome do JAR para executar (padrão: app.jar)"
	@echo ""
	@echo "Exemplos:"
	@echo "  make create-maven PROJECT_DIR=~/projects/meu-app GROUP_ID=com.empresa ARTIFACT_ID=app-web"
	@echo "  make package PROJECT_DIR=~/projects/meu-app"
	@echo "  make run-app PROJECT_DIR=~/projects/meu-app APP_PORT=8080"

# Build todos containers
all: build-all

build-all: build-tools build-astrovim build-runtime

# Java Tools Container
build-tools:
	@echo "Construindo container de ferramentas Java..."
	podman build -t $(JAVA_TOOLS_IMAGE) -f Containerfile.java-tools .

# AstroVim Container
build-astrovim:
	@echo "Construindo container do AstroVim..."
	podman build -t $(ASTROVIM_IMAGE) -f Containerfile.astrovim .

# Java Runtime Container
build-runtime:
	@echo "Construindo container de runtime Java..."
	podman build -t $(JAVA_RUNTIME_IMAGE) -f Containerfile.java-runtime .

# Criar projetos
create-maven:
	@echo "Criando projeto Maven em: $(PROJECT_DIR)"
	@echo "Group ID: $(GROUP_ID), Artifact ID: $(ARTIFACT_ID)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE) \
		mvn archetype:generate \
			-DgroupId=$(GROUP_ID) \
			-DartifactId=$(ARTIFACT_ID) \
			-DarchetypeArtifactId=maven-archetype-quickstart \
			-DinteractiveMode=false

create-gradle:
	@echo "Criando projeto Gradle em: $(PROJECT_DIR)"
	@echo "Project name: $(PROJECT_NAME)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE) \
		/bin/bash -c "gradle init --type java-application --project-name $(PROJECT_NAME) --dsl groovy --test-framework junit-jupiter"

# Desenvolvimento
compile:
	@echo "Compilando projeto em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE) \
		/bin/bash -c "if [ -f pom.xml ]; then mvn compile; elif [ -f build.gradle ]; then gradle compileJava; else echo 'Nenhum projeto Maven ou Gradle encontrado'; fi"

test:
	@echo "Executando testes em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE) \
		/bin/bash -c "if [ -f pom.xml ]; then mvn test; elif [ -f build.gradle ]; then gradle test; else echo 'Nenhum projeto Maven ou Gradle encontrado'; fi"

package:
	@echo "Empacotando projeto em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE) \
		/bin/bash -c "if [ -f pom.xml ]; then mvn clean package -DskipTests; elif [ -f build.gradle ]; then gradle clean build; else echo 'Nenhum projeto Maven ou Gradle encontrado'; fi"

# Execução
run-app:
	@echo "Executando aplicação em: $(PROJECT_DIR)"
	@echo "Porta: $(APP_PORT)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-p $(APP_PORT):$(APP_PORT) \
		-v "$(PROJECT_DIR)":/app:Z \
		$(JAVA_RUNTIME_IMAGE) \
		/bin/bash -c "\
			echo 'Procurando JAR...'; \
			ls -la target/ 2>/dev/null || ls -la build/libs/ 2>/dev/null; \
			if [ -d target ] && [ -n \"\$$(ls target/*.jar 2>/dev/null)\" ]; then \
				jar_file=\$$(ls target/*.jar | grep -E '(^target/[^/]+\.jar$$)' | head -1); \
				echo \"Executando JAR Maven: \$$jar_file\"; \
				java -jar \$$jar_file; \
			elif [ -d build/libs ] && [ -n \"\$$(ls build/libs/*.jar 2>/dev/null)\" ]; then \
				jar_file=\$$(ls build/libs/*.jar | grep -v plain | head -1); \
				echo \"Executando JAR Gradle: \$$jar_file\"; \
				java -jar \$$jar_file; \
			else \
				echo '❌ Nenhum JAR executável encontrado.'; \
				echo '📁 Conteúdo do diretório:'; \
				ls -la 2>/dev/null || echo 'Diretório vazio'; \
				exit 1; \
			fi"

run-jar:
	@echo "Executando JAR: $(JAR_FILE)"
	@echo "Porta: $(APP_PORT)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-p $(APP_PORT):$(APP_PORT) \
		-v "$(PROJECT_DIR)":/app:Z \
		$(JAVA_RUNTIME_IMAGE) \
		java -jar $(JAR_FILE)

# Editor
edit:
	@echo "Abrindo editor em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(ASTROVIM_IMAGE)

# Shells interativos
shell-tools:
	@echo "Abrindo shell de ferramentas em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/workspace:Z \
		$(JAVA_TOOLS_IMAGE)

shell-runtime:
	@echo "Abrindo shell de runtime em: $(PROJECT_DIR)"
	podman run -it --rm \
		--userns=keep-id \
		--user $(shell id -u):$(shell id -g) \
		-v "$(PROJECT_DIR)":/app:Z \
		$(JAVA_RUNTIME_IMAGE)

# Limpeza
clean-all:
	@echo "Removendo todas as imagens..."
	-podman rmi $(JAVA_TOOLS_IMAGE)
	-podman rmi $(ASTROVIM_IMAGE)
	-podman rmi $(JAVA_RUNTIME_IMAGE)
	@echo "Limpeza concluída!"

# Alvos individuais de limpeza
clean-tools:
	podman rmi $(JAVA_TOOLS_IMAGE)

clean-astrovim:
	podman rmi $(ASTROVIM_IMAGE)

clean-runtime:
	podman rmi $(JAVA_RUNTIME_IMAGE)
