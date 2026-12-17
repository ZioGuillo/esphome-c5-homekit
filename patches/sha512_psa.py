# Replace esp_mfi_sha512_* (legacy mbedtls_sha512_*) with PSA Crypto hash calls (IDF 6 / mbedTLS 4).
import re, sys
p = sys.argv[1]
s = open(p).read()
if "psa_hash_operation_t" in s:
    print("sha512 psa patch already applied"); sys.exit(0)
start = s.index("esp_mfi_sha_ctx_t esp_mfi_sha512_new(void)")
end_marker = "mbedtls_sha512_finish((mbedtls_sha512_context *) ctx, digest);\n}"
end = s.index(end_marker) + len(end_marker)
new = r'''esp_mfi_sha_ctx_t esp_mfi_sha512_new(void)
{
    psa_hash_operation_t *op = (psa_hash_operation_t *) malloc(sizeof(psa_hash_operation_t));
    if (op) *op = psa_hash_operation_init();
    return op;
}

void esp_mfi_sha512_free(esp_mfi_sha_ctx_t ctx)
{
    if (ctx) {
        psa_hash_abort((psa_hash_operation_t *)ctx);
        free(ctx);
    }
}

void esp_mfi_sha512_init(esp_mfi_sha_ctx_t ctx)
{
    if (ctx == NULL)
        return;
    psa_crypto_init();
    psa_hash_abort((psa_hash_operation_t *)ctx);
    psa_hash_setup((psa_hash_operation_t *)ctx, PSA_ALG_SHA_512);
}

void esp_mfi_sha512_update(esp_mfi_sha_ctx_t ctx, const uint8_t *input, int len)
{
    if (ctx == NULL || input == NULL)
        return;
    psa_hash_update((psa_hash_operation_t *)ctx, input, (size_t)len);
}

void esp_mfi_sha512_final(esp_mfi_sha_ctx_t ctx, uint8_t *digest)
{
    if (ctx == NULL || digest == NULL)
        return;
    size_t out_len = 0;
    psa_hash_finish((psa_hash_operation_t *)ctx, digest, 64, &out_len);
}'''
s = s[:start] + new + s[end:]
s = s.replace('#include "mbedtls/private/sha512.h"', '#include "psa/crypto.h"')
s = re.sub(r"#define mbedtls_sha512_(starts|update|finish) mbedtls_sha512_\w+\n", "", s)
open(p, "w").write(s)
print("sha512 psa patch applied")
