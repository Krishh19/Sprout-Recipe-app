package com.example.sprout

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.Signature
import java.security.cert.X509Certificate
import java.security.spec.ECGenParameterSpec

/** Only the public certificate chain and a short-lived signature leave the device. */
internal object KitchenProof {
    private const val alias = "sprout.guest.v1"
    private fun encode(data: ByteArray) = Base64.encodeToString(data, Base64.NO_WRAP)

    @Synchronized
    fun sign(payload: String): Map<String, Any> {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val chain = store.getCertificateChain(alias)
        if (chain == null || chain.any { (it as X509Certificate).notAfter.time <= System.currentTimeMillis() }) {
            val spec = KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256)
                .setAttestationChallenge(SecureRandom().generateSeed(32))
                .build()
            KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
                initialize(spec)
                generateKeyPair()
            }
        }
        val stamp = System.currentTimeMillis().toString()
        val nonce = encode(SecureRandom().generateSeed(16))
        val signature = Signature.getInstance("SHA256withECDSA").run {
            initSign(store.getKey(alias, null) as PrivateKey)
            update("sprout-v1:$stamp:$nonce:".toByteArray())
            update(payload.toByteArray())
            sign()
        }
        return mapOf("timestamp" to stamp, "nonce" to nonce, "signature" to encode(signature),
            "chain" to store.getCertificateChain(alias).map { encode(it.encoded) })
    }
}
