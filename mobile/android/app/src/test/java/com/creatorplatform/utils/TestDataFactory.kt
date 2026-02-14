package com.creatorplatform.utils

import com.creatorplatform.data.model.Content
import com.creatorplatform.data.model.ContentType
import com.creatorplatform.data.model.Tenant
import com.creatorplatform.data.model.TenantConfig
import com.creatorplatform.data.model.User
import com.creatorplatform.data.model.Purchase
import com.creatorplatform.data.model.PaymentMethod
import java.math.BigDecimal
import java.util.UUID

object TestDataFactory {
    
    fun createUser(
        id: String = UUID.randomUUID().toString(),
        tenantId: String = "tenant-1",
        email: String = "test@example.com"
    ): User {
        return User(
            id = id,
            email = email,
            phoneNumber = "+254712345678",
            tenantId = tenantId,
            displayName = "Test User",
            avatarUrl = null,
            createdAt = System.currentTimeMillis()
        )
    }
    
    fun createTenant(
        id: String = "tenant-1",
        name: String = "Test Tenant"
    ): Tenant {
        return Tenant(
            id = id,
            name = name,
            subdomain = "test",
            logoUrl = null,
            primaryColor = "#007AFF",
            secondaryColor = "#FFFFFF",
            config = createTenantConfig(tenantId = id)
        )
    }
    
    fun createTenantConfig(tenantId: String = "tenant-1"): TenantConfig {
        return TenantConfig(
            tenantId = tenantId,
            allowGoogleSignIn = true,
            allowOtpLogin = true,
            allowEmailLogin = true,
            enableOfflineMode = true,
            maxCacheSize = 100L * 1024 * 1024,
            supportedPaymentMethods = listOf(PaymentMethod.MPESA),
            contentTypes = listOf(ContentType.VIDEO, ContentType.AUDIO, ContentType.IMAGE),
            maxUploadSize = 500L * 1024 * 1024
        )
    }
    
    fun createContent(
        id: String = UUID.randomUUID().toString(),
        tenantId: String = "tenant-1",
        title: String = "Test Content"
    ): Content {
        return Content(
            id = id,
            tenantId = tenantId,
            title = title,
            description = "Test description",
            type = ContentType.VIDEO,
            price = BigDecimal("99.99"),
            creatorId = "creator-1",
            creatorName = "Test Creator",
            thumbnailUrl = "https://example.com/thumb.jpg",
            previewUrl = "https://example.com/preview.mp4",
            fileUrl = "https://example.com/file.mp4",
            fileSize = 1024 * 1024 * 100L,
            duration = 600,
            isPurchased = false,
            isDownloaded = false,
            createdAt = System.currentTimeMillis(),
            updatedAt = System.currentTimeMillis()
        )
    }
    
    fun createPurchase(
        id: String = UUID.randomUUID().toString(),
        userId: String = "user-1",
        contentId: String = "content-1",
        amount: BigDecimal = BigDecimal("99.99")
    ): Purchase {
        return Purchase(
            id = id,
            userId = userId,
            contentId = contentId,
            amount = amount,
            currency = "KES",
            paymentMethod = PaymentMethod.MPESA,
            status = Purchase.Status.COMPLETED,
            transactionId = "TXN${System.currentTimeMillis()}",
            createdAt = System.currentTimeMillis()
        )
    }
    
    fun createContentList(tenantId: String = "tenant-1", count: Int = 10): List<Content> {
        return (1..count).map { index ->
            createContent(
                id = "content-$index",
                tenantId = tenantId,
                title = "Content $index"
            )
        }
    }
    
    fun createUserList(tenantId: String = "tenant-1", count: Int = 5): List<User> {
        return (1..count).map { index ->
            createUser(
                id = "user-$index",
                tenantId = tenantId,
                email = "user$index@example.com"
            )
        }
    }
}
