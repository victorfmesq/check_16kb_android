# check-16kb-android.sh

Script para verificar se as bibliotecas compartilhadas (`.so`) de um arquivo AAB (Android App Bundle) estão corretamente alinhadas para o suporte a page size de 16KB.

## Pré-requisitos

- **Java** (necessário para o bundletool)
- **bundletool** instalado e acessível no PATH
- **Android SDK** com **NDK 28.x** instalado
- Variável de ambiente `ANDROID_HOME` configurada

## Instalação das dependências (se necessário)

### macOS/Linux

```bash
# Java
brew install openjdk@17  # macOS
# ou
sudo apt install openjdk-17-jdk  # Ubuntu/Debian

# bundletool (baixar jar)
curl -L -o bundletool.jar https://github.com/google/bundletool/releases/latest/download/bundletool-all.jar
# Adicionar ao PATH ou usar via java -jar bundletool.jar
```

### Windows

```powershell
# Java (via chocolatey)
choco install openjdk17

# bundletool (baixar jar)
Invoke-WebRequest -Uri "https://github.com/google/bundletool/releases/latest/download/bundletool-all.jar" -OutFile "bundletool.jar"
```

## Como dar permissão de execução ao script

### macOS / Linux

Abra o terminal e execute:

```bash
chmod +x teste/check-16kb-android.sh
```

### Windows

No Windows, você pode executar o script usando:

1. **WSL (Windows Subsystem for Linux)**:

   ```bash
   chmod +x teste/check-16kb-android.sh
   ./teste/check-16kb-android.sh "C:\caminho\completo\do\app.aab"
   ```

2. **Git Bash** (incluído no Git for Windows):

   ```bash
   chmod +x teste/check-16kb-android.sh
   ./teste/check-16kb-android.sh "C:/caminho/completo/do/app.aab"
   ```

3. **PowerShell** (usando o interpretador bash):
   ```powershell
   wsl bash -c "chmod +x teste/check-16kb-android.sh && ./teste/check-16kb-android.sh '$(wslpath -a "C:\caminho\completo\do\app.aab")'"
   ```

## Como usar o script

```bash
./teste/check-16kb-android.sh <caminho-completo-do-arquivo-aab>
```

### Exemplo

```bash
# macOS/Linux
./teste/check-16kb-android.sh /Users/usuario/projetos/app/build/outputs/bundle/release/app.aab

# Windows (WSL/Git Bash)
./teste/check-16kb-android.sh "C:\Users\usuario\projetos\app\build\outputs\bundle\release\app.aab"
```

## Saída esperada

O script irá:

1. Gerar os APKs para a ABI `arm64-v8a`
2. Extrair as bibliotecas `.so` dos APKs
3. Verificar o alinhamento de cada segmento PT_LOAD
4. Exibir ✅ para bibliotecas 16KB-safe e ❌ para as que não estão

**Resultado positivo (16KB-safe):**

```
✅ libnome-da-biblioteca.so
✅ outra-biblioteca.so

==> Resumo:
   APKs analisados:       3
   .so analisadas (arm64-v8a): 15
✅ 16KB SAFE (arm64-v8a): nenhuma .so com PT_LOAD incompatível.
```

**Resultado negativo (não 16KB-safe):**

```
❌ libnome-da-biblioteca.so (APK=base.apk)
❌ outra-biblioteca.so (APK=base.apk)

==> Resumo:
   APKs analisados:       3
   .so analisadas (arm64-v8a): 15
❌ NÃO 16KB SAFE (arm64-v8a). Bibliotecas com problema:
 - libnome-da-biblioteca.so
 - outra-biblioteca.so

Ação objetiva:
1) As libs acima precisam ser recompiladas/alinhadas para 16KB (toolchain/linker).
2) Se alguma delas vier de AAR/prebuilt, atualize para uma versão 16KB-safe.
```

## Solução de problemas

| Erro                               | Solução                                                          |
| ---------------------------------- | ---------------------------------------------------------------- |
| `ANDROID_HOME não definido`        | Configure a variável `ANDROID_HOME` apontando para o SDK Android |
| `NDK 28.x não encontrado`          | Instale o NDK 28.x via Android Studio SDK Manager                |
| `llvm-readelf não encontrado`      | Verifique se o NDK 28.x está corretamente instalado              |
| `Nenhuma .so arm64-v8a encontrada` | Confirme se o AAB contém ABI arm64-v8a                           |

## Licença

Este script é fornecido como está, para uso em projetos Android.
