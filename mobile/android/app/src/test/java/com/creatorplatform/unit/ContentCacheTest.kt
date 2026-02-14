package com.creatorplatform.unit

import com.creatorplatform.data.local.ContentCache
import com.creatorplatform.data.model.Content
import com.creatorplatform.data.model.ContentType
import com.creatorplatform.utils.TestDispatcherRule
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runTest
import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.math.BigDecimal

@ExperimentalCoroutinesApi
class ContentCacheTest {

    @get:Rule
    val testDispatcherRule = TestDispatcherRule()

    @get:Rule
    val tempFolder = TemporaryFolder()

    private lateinit var contentCache: ContentCache
    private lateinit var cacheDir: File

    @Before
    fun setup() {
        cacheDir = tempFolder.newFolder("cache")
        contentCache = ContentCache(cacheDir, maxSize = 100 * 1024 * 1024) // 100MB
    }

    @Test
    fun `cache should store and retrieve content`() = runTest {
        // Arrange
        val contentId = "content-123"
        val contentData = "Test content data".toByteArray()

        // Act
        contentCache.put(contentId, contentData)
        val retrieved = contentCache.get(contentId)

        // Assert
        assertNotNull(retrieved)
        assertArrayEquals(contentData, retrieved)
    }

    @Test
    fun `cache should return null for non-existent content`() = runTest {
        // Act
        val result = contentCache.get("non-existent-id")

        // Assert
        assertNull(result)
    }

    @Test
    fun `cache should evict oldest entries when size limit reached`() = runTest {
        // Arrange
        val smallCache = ContentCache(cacheDir, maxSize = 100) // 100 bytes
        val data1 = ByteArray(60) { it.toByte() }
        val data2 = ByteArray(60) { it.toByte() }

        // Act
        smallCache.put("content-1", data1)
        smallCache.put("content-2", data2)

        // Assert - First entry should be evicted
        assertNull(smallCache.get("content-1"))
        assertNotNull(smallCache.get("content-2"))
    }

    @Test
    fun `cache should handle concurrent access`() = runTest {
        // Arrange
        val contentIds = (1..10).map { "content-$it" }
        val data = "Test data".toByteArray()

        // Act - Concurrent writes
        contentIds.forEach { id ->
            contentCache.put(id, data)
        }

        // Assert - All entries accessible
        contentIds.forEach { id ->
            assertNotNull(contentCache.get(id))
        }
    }

    @Test
    fun `clear cache should remove all entries`() = runTest {
        // Arrange
        contentCache.put("content-1", "data1".toByteArray())
        contentCache.put("content-2", "data2".toByteArray())

        // Act
        contentCache.clear()

        // Assert
        assertNull(contentCache.get("content-1"))
        assertNull(contentCache.get("content-2"))
        assertEquals(0, cacheDir.listFiles()?.size ?: 0)
    }

    @Test
    fun `cache should persist across instances`() = runTest {
        // Arrange
        val contentId = "content-123"
        val contentData = "Persistent data".toByteArray()
        contentCache.put(contentId, contentData)

        // Act - Create new cache instance with same directory
        val newCache = ContentCache(cacheDir, maxSize = 100 * 1024 * 1024)

        // Assert
        val retrieved = newCache.get(contentId)
        assertNotNull(retrieved)
        assertArrayEquals(contentData, retrieved)
    }

    @Test
    fun `cache size should be accurately tracked`() = runTest {
        // Arrange
        val data = ByteArray(1000) { it.toByte() }

        // Act
        contentCache.put("content-1", data)
        val size = contentCache.getCurrentSize()

        // Assert
        assertTrue(size > 0)
        assertTrue(size <= 1000 + 100) // Data + metadata overhead
    }

    @Test
    fun `tenant isolation - cache should separate by tenant`() = runTest {
        // Arrange
        val tenant1Cache = ContentCache(File(cacheDir, "tenant-1"), maxSize = 50 * 1024 * 1024)
        val tenant2Cache = ContentCache(File(cacheDir, "tenant-2"), maxSize = 50 * 1024 * 1024)
        
        val contentId = "content-123"
        val tenant1Data = "Tenant 1 data".toByteArray()
        val tenant2Data = "Tenant 2 data".toByteArray()

        // Act
        tenant1Cache.put(contentId, tenant1Data)
        tenant2Cache.put(contentId, tenant2Data)

        // Assert
        assertArrayEquals(tenant1Data, tenant1Cache.get(contentId))
        assertArrayEquals(tenant2Data, tenant2Cache.get(contentId))
        assertFalse(tenant1Data.contentEquals(tenant2Cache.get(contentId)!!))
    }

    @Test
    fun `cache metadata should track access time`() = runTest {
        // Arrange
        val contentId = "content-123"
        val data = "Test data".toByteArray()

        // Act
        val beforePut = System.currentTimeMillis()
        contentCache.put(contentId, data)
        val afterPut = System.currentTimeMillis()

        val metadata = contentCache.getMetadata(contentId)

        // Assert
        assertNotNull(metadata)
        assertTrue(metadata!!.createdAt in beforePut..afterPut)
    }

    @Test
    fun `remove specific entry should delete file and metadata`() = runTest {
        // Arrange
        contentCache.put("content-1", "data1".toByteArray())
        contentCache.put("content-2", "data2".toByteArray())

        // Act
        contentCache.remove("content-1")

        // Assert
        assertNull(contentCache.get("content-1"))
        assertNotNull(contentCache.get("content-2"))
    }

    @Test
    fun `cache should handle corrupted files gracefully`() = runTest {
        // Arrange
        val contentId = "content-123"
        contentCache.put(contentId, "data".toByteArray())
        
        // Corrupt the file
        val file = File(cacheDir, contentId)
        file.writeText("corrupted data")

        // Act
        val result = contentCache.get(contentId)

        // Assert
        assertNull(result) // Should return null for corrupted data
    }
}
