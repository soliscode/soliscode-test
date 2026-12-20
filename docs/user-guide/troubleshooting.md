# Troubleshooting and FAQ

## Before you start

1. Check which version you use: the `<version>` of `com.soliscode:soliscode-test` in your POM, or `mvn -B dependency:tree -Dincludes=com.soliscode`.
2. Check that Maven resolves it, and `soliscode-performance-api` at 1.1.0 or later: the same `dependency:tree` lists both.
3. Search the [existing issues](https://github.com/soliscode/soliscode-test/issues?q=is%3Aissue).

## Installation

### Maven cannot find `com.soliscode:soliscode-test:1.0.0`

**Cause:** Maven downloads SolisCode Test from Maven Central, and could not: the build ran offline (`-o`), your Maven settings send every download to a mirror that does not have Central's artifacts, or the version is before 1.0.0. Releases 0.1.1 to 0.1.8 were never deployed, and the older `org.soliscode:soliscode-test` is another library.
**Fix:** build once with the network, through a mirror that has Central, and use 1.0.0 or later, as [Installation](getting-started/installation.md) says.

### Maven picks a `soliscode-performance-api` older than 1.1.0

**Cause:** your project manages `com.soliscode:soliscode-performance-api` at an older version, usually through a SolisCode parent before 1.1.0. A managed version wins over the one SolisCode Test asks for.
**Fix:** move your `<parent>` to `com.soliscode:soliscode-parent` 1.1.0 or a later 1.1 release, or manage `soliscode-performance-api` at 1.1.0 or later yourself, as [Installation](getting-started/installation.md#the-soliscode-parent-or-soliscode-performance-api) says. `mvn -B dependency:tree -Dincludes=com.soliscode` shows the version Maven picked.

### Maven cannot find `com.soliscode:soliscode-parent`

**Cause:** your project builds on the SolisCode parent, which Maven downloads from Maven Central. It cannot when it is offline (`-o`), when your Maven settings send every download to a mirror that does not have Central's artifacts, or for a parent before 1.1.0, which was never deployed.
**Fix:** build once with the network, through a mirror that has Central, with the parent at 1.1.0 or later.

### `UnsupportedClassVersionError` when your tests run

**Cause:** SolisCode Test is compiled for Java 25, and your tests run on an older JVM.
**Fix:** run Maven, and Surefire's forked JVM, on Java 25.

## Runtime

### A contract fails on a method your class does not support

**Cause:** the contract assumes every optional method is supported, and your class throws `UnsupportedOperationException`.
**Fix:** call `doesNotSupportMethod(...)` in your test class's constructor for each such method, or `doesNotSupportModification()` for a collection that cannot be changed ([Configuration](reference/configuration.md#optional-methods)).

### Tests about `null` fail with `NullPointerException`

**Cause:** your class refuses `null`, and the contract was not told.
**Fix:** implement `DoesNotPermitNulls` for a collection, or override `permitNullKeys()` and `permitNullValues()` to return `false` for a map.

### `equals` and `hashCode` tests fail for a queue or a synchronized wrapper

**Cause:** the class keeps `Object`'s identity equality, as most queues and `Collections.synchronizedCollection` do.
**Fix:** override `equalsComparesValues()` to return `false`, or call `doesNotSupportMethod(ObjectMethods.EQUALS)` and `doesNotSupportMethod(ObjectMethods.HASH_CODE)`.

### A JUnit test class finds no tests

**Cause:** the class implements no contract, or it is not run as a test class: it is abstract, it is a non-static inner class that is not `@Nested`, or its name is not one Maven's Surefire includes by default (`*Test`, `*Tests`, `Test*`, `*TestCase`).
**Fix:** check that the class is concrete, implements the contract, extends `AbstractTest`, and is named `…Test`.

### A thread-safety test times out

**Cause:** a deadlock, an operation that waits for another thread that never comes, or operations too slow for the iterations; a contract's `clear` on an `AbstractList` subclass that does not override it is the last kind.
**Fix:** see [ContentionCoordinator timeouts](reference/errors.md#contentioncoordinator-timeouts).

## Performance

### The test run is slow

**Cause:** a contract runs many tests, each on new instances, and the thread-safety contracts run each of theirs 5 times, under contention.
**Fix:** run the thread-safety contracts in their own test classes, and leave the slow tags out of a quick build: `mvn -B -DexcludedGroups=very-slow test` ([Test tags](reference/configuration.md#test-tags)).

## Frequently asked questions

### Do I need to declare JUnit?

No. SolisCode Test depends on `junit-jupiter`, with its engine, at compile scope, so your tests get JUnit 6 from it. Declare it yourself only to pin another version, which must still be JUnit 6.

### Can I run only some of a contract's tests?

Yes: implement the method contract alone (`contract.list.GetContract`, say) rather than the interface's contract, or select methods with Surefire's `-Dtest='YourTest#get*'`.

### Does a passing contract prove my class correct?

It shows your class passes every test of the interface's contract, and each of those tests is known to catch the faults of the [breakable](concepts/breakables.md) it was checked against. It does not test what the interface leaves to your class, such as its performance or its own methods.

## Still stuck?

[Open an issue](https://github.com/soliscode/soliscode-test/issues/new). Include the version you use, your Java version and operating system, the code that fails, and the whole error output. For a security problem, don't open an issue: report it privately ([Security response](../developer-guide/maintainers/security.md)).

## See also

- [Error reference](reference/errors.md)
- [Installation](getting-started/installation.md)
