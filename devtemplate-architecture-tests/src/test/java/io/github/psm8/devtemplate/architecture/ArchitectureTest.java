package io.github.psm8.devtemplate.architecture;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;
import static io.github.psm8.archunit.HexagonalArchitectureRules.hexagonal;

import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;
import io.github.psm8.archunit.DomainOrientedLayout;
import io.github.psm8.archunit.HexagonalLayout;
import io.github.psm8.archunit.RuleMode;
import org.springframework.boot.SpringBootConfiguration;

/**
 * One ps-archunit tier per app module, plus the cross-module rules the library does not cover. This module depends on
 * every production module, so the rules see the whole codebase. Add one {@code @ArchTest} per new app.
 */
@AnalyzeClasses(packages = "io.github.psm8.devtemplate", importOptions = ImportOption.DoNotIncludeTests.class)
class ArchitectureTest {

    @ArchTest
    static final ArchRule app = hexagonal(app("io.github.psm8.devtemplate.app"));

    @ArchTest
    static final ArchRule appsDoNotDependOnEachOther = slices().matching("io.github.psm8.devtemplate.(*)..")
            .should()
            .notDependOnEachOther()
            .because("apps talk through their APIs, never through each other's classes");

    @ArchTest
    static final ArchRule bootApplicationsAreNamedApplication = classes()
            .that()
            .areAnnotatedWith(SpringBootConfiguration.class)
            .should()
            .haveSimpleNameEndingWith("Application");

    /** Library package convention; no framework annotations on the domain; setters and builders fail the build. */
    private static HexagonalLayout app(String basePackage) {
        return HexagonalLayout.of(DomainOrientedLayout.builder(basePackage)
                .domainModelFrameworkPackages()
                .setterMode(RuleMode.FAIL)
                .builderMode(RuleMode.FAIL)
                .build());
    }
}
