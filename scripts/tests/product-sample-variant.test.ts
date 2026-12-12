import assert from 'node:assert/strict';
import test from 'node:test';
import { shopifyProductToShopProduct } from '../../services/shopify/adapter';
import type { ShopifyProduct, ShopifyProductVariant } from '../../services/shopify/types';

// Samples are sold only on /vzorky: that cart carries `_orostone_flow = samples`, which is how alfapureo-order
// and sample-status recognise a sample order. A decor in Shopify can still carry a "Vzorka" variant from the
// old flow. Put into the slab cart, it makes an order that is never sent to Alfapureo and never listed as
// stuck, so the product the site works with must carry one variant for the cart: the slab's.

const SLAB = 'gid://shopify/ProductVariant/101';
const SAMPLE = 'gid://shopify/ProductVariant/202';

function variant(id: string, title: string, amount: string, sku: string): ShopifyProductVariant {
  return {
    id,
    title,
    availableForSale: true,
    price: { amount, currencyCode: 'EUR' },
    compareAtPrice: null,
    selectedOptions: [{ name: 'Title', value: title }],
    image: null,
    sku,
    weight: null,
    weightUnit: null,
  };
}

const slab = variant(SLAB, 'Default Title', '1979.00', 'MN741CY321612');
const sample = variant(SAMPLE, 'Vzorka 10 × 10 cm', '0.00', 'MN741CY-SAMPLE');

function decor(variants: ShopifyProductVariant[]): ShopifyProduct {
  return {
    id: 'gid://shopify/Product/1',
    handle: 'nero-margiua',
    title: 'NERO MARGIUA',
    description: 'Sýta čierna farba a tenké biele žily.',
    descriptionHtml: '<p>Sýta čierna farba a tenké biele žily.</p>',
    vendor: 'Orostone',
    productType: 'Sintered Stone',
    tags: [],
    availableForSale: true,
    images: { edges: [{ node: { url: 'https://cdn.shopify.com/s/files/1/nero.jpg', altText: null, width: 1600, height: 800 } }] },
    variants: { edges: variants.map((node) => ({ node })) },
    priceRange: {
      minVariantPrice: { amount: '0.00', currencyCode: 'EUR' },
      maxVariantPrice: { amount: '1979.00', currencyCode: 'EUR' },
    },
    metafields: [],
  };
}

/** Every Shopify variant id the product carries, under any field. */
function variantIds(product: object): string[] {
  return JSON.stringify(product).match(/gid:\/\/shopify\/ProductVariant\/\d+/g) ?? [];
}

const orders: Array<[string, ShopifyProductVariant[]]> = [
  ['listed after the slab', [slab, sample]],
  ['listed before the slab', [sample, slab]],
];

for (const [where, variants] of orders) {
  test(`a decor with a sample variant ${where} carries only the slab variant for the cart`, () => {
    const product = shopifyProductToShopProduct(decor(variants));
    assert.equal(product.shopifyVariantId, SLAB);
    assert.deepEqual(variantIds(product), [SLAB]);
  });
}
