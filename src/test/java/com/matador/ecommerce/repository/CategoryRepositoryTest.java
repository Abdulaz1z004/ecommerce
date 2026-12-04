package com.matador.ecommerce.repository;


import com.matador.ecommerce.entity.Category;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.dao.DataIntegrityViolationException;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
class CategoryRepositoryTest {

    private final CategoryRepository categoryRepository;

    @Autowired
    CategoryRepositoryTest(CategoryRepository categoryRepository) {
        this.categoryRepository = categoryRepository;
    }

    @Test
    void saveAssignsIdAndTimestamps() {
        Category saved = categoryRepository.saveAndFlush(
                new Category("Shoes", "test-shoes", "All kinds of shoes", null));
        assertThat(saved.getId()).isNotNull();
        assertThat(saved.getCreatedAt()).isNotNull();
        assertThat(saved.getUpdatedAt()).isNotNull();
        assertThat(saved.isActive()).isTrue();
    }

    @Test
    void findBySlugReturnsCategoryWithItsParent() {
        Category parent = categoryRepository.saveAndFlush(
                new Category("Clothing", "test-clothing", null, null));
        categoryRepository.saveAndFlush(
                new Category("Jackets", "test-jackets", null, parent));

        Category found = categoryRepository.findBySlug("test-jackets").orElseThrow();

        assertThat(found.getName()).isEqualTo("Jackets");
        assertThat(found.getParent().getId()).isEqualTo(parent.getId());
    }

    @Test
    void existsBySlugReflectsWhatIsStored() {
        categoryRepository.saveAndFlush(new Category("Bags", "test-bags", null, null));

        assertThat(categoryRepository.existsBySlug("test-bags")).isTrue();
        assertThat(categoryRepository.existsBySlug("test-does-not-exist")).isFalse();
    }

    @Test
    void duplicateSlugIsRejectedByTheDatabase() {
        categoryRepository.saveAndFlush(new Category("Hats", "test-hats", null, null));

        assertThatThrownBy(()-> categoryRepository.saveAndFlush(
                new Category("Other hats", "test-hats", null, null)))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void categoryCannotBeItsParent() {
        Category category = new Category("Toys", "test-toys", null, null);

        assertThatThrownBy(() -> category.moveTo(category))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
