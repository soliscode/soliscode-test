# Installation

## Requirements

| Requirement | Version | Notes |
|---|---|---|
| Java | 25 | A JDK on the `PATH` |
| Maven | 3.9 or later | |
| JUnit | 6 | It comes with SolisCode Test: you need not declare it |
| Operating system | macOS or Linux | |

## Install

SolisCode Test is on Maven Central, from 1.0.0 on. There is nothing to build or install yourself: add the dependency, and Maven downloads it, with what it needs, the first time a build uses it.

### Add it to your POM

SolisCode Test is for your tests, so add it in the `test` scope:

```xml
<dependency>
  <groupId>com.soliscode</groupId>
  <artifactId>soliscode-test</artifactId>
  <version>1.0.0</version>
  <scope>test</scope>
</dependency>
```

It brings JUnit 6 (`junit-jupiter`, with its engine and `junit-jupiter-params`), JSpecify, OpenTest4J, HdrHistogram and `soliscode-performance-api`, so your tests need no other dependency to run a contract. Maven's Surefire runs them as it runs any JUnit test.

### The SolisCode parent, or `soliscode-performance-api`

SolisCode Test depends on `com.soliscode:soliscode-performance-api` at 1.1.0 or later. Maven picks that version for you, unless your project manages the library at another:

- If your project builds on the SolisCode parent, `com.soliscode:soliscode-parent`, use 1.1.0 or a later 1.1 release, from Maven Central. An older parent manages `soliscode-performance-api` down to its own version, older than SolisCode Test needs.
- If your project manages `soliscode-performance-api` itself, in its `<dependencyManagement>`, manage it at 1.1.0 or later.

A dependency does not bring its build settings. If your project is not on the SolisCode parent, which sets both, compile for Java 25, and use a Surefire that runs JUnit 6 (3.6.0 does; the version Maven picks by default depends on your Maven):

```xml
<properties>
  <maven.compiler.release>25</maven.compiler.release>
</properties>

<build>
  <plugins>
    <plugin>
      <groupId>org.apache.maven.plugins</groupId>
      <artifactId>maven-surefire-plugin</artifactId>
      <version>3.6.0</version>
    </plugin>
  </plugins>
</build>
```

### From source

To build `main` rather than a release, see [Building](../../developer-guide/getting-started/building.md) in the developer guide. `main` installs into your local Maven repository as `1.0-SNAPSHOT`.

## Verify the installation

```sh
mvn -B dependency:tree -Dincludes=com.soliscode
```

It lists SolisCode Test, at the version in your POM, and `soliscode-performance-api` under it, at 1.1.0 or later:

```text
[INFO] \- com.soliscode:soliscode-test:jar:1.0.0:test
[INFO]    \- com.soliscode:soliscode-performance-api:jar:1.1.0:test
```

## Uninstall

Remove the dependency from your POM. Maven keeps the jars it downloaded in your local Maven repository, where they do no harm.

## See also

- [First steps](first-steps.md)
- [Troubleshooting](../troubleshooting.md#installation)
