package com.creatorplatform.unit

import com.creatorplatform.data.model.Content
import com.creatorplatform.data.model.ContentType
import com.creatorplatform.data.repository.ContentRepository
import com.creatorplatform.ui.content.ContentListViewModel
import com.creatorplatform.utils.TestDispatcherRule
import io.mockk.coEvery
import io.mockk.coVerify
import io.mockk.mockk
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test

@ExperimentalCoroutinesApi
class ContentListViewModelTest {

    @get:Rule
    val testDispatcherRule = TestDispatcherRule()

    private lateinit var viewModel: ContentListViewModel
    private lateinit var contentRepository: ContentRepository

    @Before
    fun setup() {
        contentRepository = mockk()
        viewModel = ContentListViewModel(contentRepository)
    }

    @Test
    fun `loadContent should update state with content list on success`() = runTest {
        val mockContent = listOf(
            createMockContent("1", "Test Video 1"),
            createMockContent("2", "Test Video 2")
        )
        
        coEvery { contentRepository.getContent(any()) } returns Result.success(mockContent)

        viewModel.loadContent()

        assertTrue(viewModel.uiState.value.content.isNotEmpty())
        assertEquals(2, viewModel.uiState.value.content.size)
    }

    @Test
    fun `loadContent should update state with error on failure`() = runTest {
        coEvery { contentRepository.getContent(any()) } returns 
            Result.failure(Exception("Network error"))

        viewModel.loadContent()

        assertTrue(viewModel.uiState.value.error != null)
    }

    @Test
    fun `searchContent should filter results`() = runTest {
        val mockContent = listOf(
            createMockContent("1", "Kotlin Tutorial"),
            createMockContent("2", "Java Tutorial")
        )
        
        coEvery { contentRepository.searchContent(any(), any()) } returns Result.success(mockContent)

        viewModel.searchContent("Kotlin")

        assertTrue(viewModel.uiState.value.content.any { it.title.contains("Kotlin") })
    }

    @Test
    fun `filterByCategory should filter content by type`() = runTest {
        val videoContent = createMockContent("1", "Video", ContentType.VIDEO)
        
        coEvery { contentRepository.getContentByType(any(), any()) } returns Result.success(listOf(videoContent))

        viewModel.filterByCategory("VIDEO")

        coVerify { contentRepository.getContentByType(any(), ContentType.VIDEO) }
    }

    @Test
    fun `refreshContent should reload content`() = runTest {
        val mockContent = listOf(createMockContent("1", "Refreshed Content"))
        
        coEvery { contentRepository.refreshContent(any()) } returns Result.success(mockContent)

        viewModel.refreshContent()

        coVerify { contentRepository.refreshContent(any()) }
    }

    @Test
    fun `loadMoreContent should append to existing list`() = runTest {
        val existingContent = listOf(createMockContent("1", "Existing"))
        val newContent = listOf(createMockContent("2", "New"))
        
        coEvery { contentRepository.getContent(any()) } returns Result.success(existingContent)
        coEvery { contentRepository.loadMore(any(), any()) } returns Result.success(newContent)

        viewModel.loadContent()
        viewModel.loadMoreContent()

        assertTrue(viewModel.uiState.value.content.size > 1)
    }

    @Test
    fun `downloadContent should initiate download`() = runTest {
        val content = createMockContent("1", "Downloadable")
        
        coEvery { contentRepository.downloadContent(any()) } returns Result.success(Unit)

        viewModel.downloadContent(content)

        coVerify { contentRepository.downloadContent(any()) }
    }

    private fun createMockContent(id: String, title: String, type: ContentType = ContentType.VIDEO): Content {
        return Content(
            id = id,
            tenantId = "tenant-1",
            title = title,
            description = "Description",
            type = type,
            price = java.math.BigDecimal("99.99"),
            creatorId = "creator-1",
            creatorName = "Creator",
            thumbnailUrl = null,
            previewUrl = null,
            fileUrl = null,
            fileSize = 1024 * 1024 * 100L,
            duration = 600,
            isPurchased = false,
            isDownloaded = false,
            createdAt = System.currentTimeMillis(),
            updatedAt = System.currentTimeMillis()
        )
    }
}
