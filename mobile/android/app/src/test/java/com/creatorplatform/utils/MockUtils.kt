package com.creatorplatform.utils

import com.creatorplatform.data.model.Content
import com.creatorplatform.data.model.Tenant
import com.creatorplatform.data.model.User
import io.mockk.MockKMatcherScope
import io.mockk.MockKScope
import io.mockk.every
import io.mockk.mockk
import io.mockk.mockkObject
import java.math.BigDecimal

object MockUtils {
    
    inline fun <reified T : Any> mockkObjectRelaxed(): T {
        return mockk(relaxed = true)
    }
    
    fun createMockUser(overrides: Map<String, Any?> = emptyMap()): User {
        val user = User(
            id = "test-user-id",
            email = "test@example.com",
            phoneNumber = "+254712345678",
            tenantId = "tenant-1",
            displayName = "Test User",
            avatarUrl = null,
            createdAt = System.currentTimeMillis()
        )
        return applyOverrides(user, overrides)
    }
    
    fun createMockTenant(overrides: Map<String, Any?> = emptyMap()): Tenant {
        val tenant = Tenant(
            id = "tenant-1",
            name = "Test Tenant",
            subdomain = "test",
            logoUrl = null,
            primaryColor = "#007AFF",
            secondaryColor = "#FFFFFF",
            config = mockk(relaxed = true)
        )
        return applyOverrides(tenant, overrides)
    }
    
    fun createMockContent(overrides: Map<String, Any?> = emptyMap()): Content {
        val content = Content(
            id = "test-content-id",
            tenantId = "tenant-1",
            title = "Test Content",
            description = "Test Description",
            type = com.creatorplatform.data.model.ContentType.VIDEO,
            price = BigDecimal("99.99"),
            creatorId = "creator-1",
            creatorName = "Test Creator",
            thumbnailUrl = "https://example.com/thumb.jpg",
            previewUrl = null,
            fileUrl = "https://example.com/file.mp4",
            fileSize = 1024 * 1024 * 100L,
            duration = 600,
            isPurchased = false,
            isDownloaded = false,
            createdAt = System.currentTimeMillis(),
            updatedAt = System.currentTimeMillis()
        )
        return applyOverrides(content, overrides)
    }
    
    @Suppress("UNCHECKED_CAST")
    private fun <T> applyOverrides(obj: T, overrides: Map<String, Any?>): T {
        if (overrides.isEmpty()) return obj
        
        val result = obj as? MutableMap<String, Any?> 
            ?: return obj
        
        overrides.forEach { (key, value) ->
            result[key] = value
        }
        
        return obj
    }
    
    fun MockKMatcherScope.anyTenantId(): String = match {
        it is String && it.startsWith("tenant-")
    }
    
    fun MockKMatcherScope.anyContentId(): String = match {
        it is String && it.startsWith("content-")
    }
    
    fun MockKMatcherScope.anyUserId(): String = match {
        it is String && it.startsWith("user-")
    }
    
    fun <T> everyMock(block: MockKScope.() -> T): T {
        return mockk(block)
    }
}
