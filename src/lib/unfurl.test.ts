import assert from "node:assert/strict";
import { addressFromHost, createPinnedLookup, fallbackProduct, isPrivateAddress, looksLikeBlockedPage, normalizeProductLink, parseProductHtml, rupeesFromPrice } from "./unfurl";

assert.equal(isPrivateAddress("127.0.0.1"), true);
assert.equal(isPrivateAddress("10.1.2.3"), true);
assert.equal(isPrivateAddress("192.168.1.9"), true);
assert.equal(isPrivateAddress("169.254.169.254"), true);
assert.equal(isPrivateAddress("8.8.8.8"), false);
assert.equal(isPrivateAddress("::1"), true);
assert.equal(addressFromHost("2130706433"), "127.0.0.1");
assert.equal(isPrivateAddress(addressFromHost("2130706433") ?? ""), true);
assert.equal(addressFromHost("8.8.8.8"), "8.8.8.8");
assert.equal(isPrivateAddress("::ffff:7f00:1"), true);
assert.equal(isPrivateAddress("::ffff:a9fe:a9fe"), true);
assert.equal(isPrivateAddress("0:0:0:0:0:ffff:7f00:1"), true);
assert.equal(isPrivateAddress("::ffff:127.0.0.1"), true);
assert.equal(isPrivateAddress("::ffff:8.8.8.8"), false);
assert.equal(isPrivateAddress("0:0:0:0:0:0:0:1"), true);
assert.equal(isPrivateAddress("64:ff9b::7f00:1"), true);
assert.equal(isPrivateAddress("64:ff9b::127.0.0.1"), true);
assert.equal(isPrivateAddress("64:ff9b::808:808"), true);
assert.equal(isPrivateAddress("64:ff9b:1::a9fe:a9fe"), true);
assert.equal(isPrivateAddress("2002:7f00:1::"), true);
assert.equal(isPrivateAddress("2001:0::80ff:fffe"), true);
assert.equal(isPrivateAddress("::7f00:1"), true);
assert.equal(isPrivateAddress("::ffff:0:7f00:1"), true);
assert.equal(isPrivateAddress("2001:4860:4860::8888"), false);
assert.equal(isPrivateAddress("febf::1"), true);
assert.equal(addressFromHost("::ffff:7f00:1"), "127.0.0.1");
assert.equal(addressFromHost("::ffff:a9fe:a9fe"), "169.254.169.254");

assert.equal(rupeesFromPrice("1,299", null), 1299);
assert.equal(rupeesFromPrice("19.99", "USD"), null);
assert.equal(rupeesFromPrice("850.40", "INR"), 850);

const product = parseProductHtml(
  `<html><head>
    <meta property="og:title" content="Linen shirt | Example Shop">
    <meta property="og:image" content="https://cdn.example/shirt.jpg">
    <meta property="product:price:amount" content="1850">
    <meta property="product:price:currency" content="INR">
  </head></html>`,
  "https://shop.example/shirt",
);
assert.equal(product.title, "Linen shirt");
assert.equal(product.imageUrl, "https://cdn.example/shirt.jpg");
assert.equal(product.amountRupees, 1850);
assert.equal(product.merchant, "shop.example");
assert.equal(product.partial, false);

const blinkit = fallbackProduct("https://blinkit.com/prn/amul-butter/prid/28");
assert.equal(blinkit?.merchant, "Blinkit");
assert.equal(blinkit?.title, "Amul Butter");
assert.equal(blinkit?.partial, true);
assert.equal(blinkit?.imageUrl, "");

const amazon = fallbackProduct("https://www.amazon.in/Prestige-Deluxe-Kettle/dp/B07PFFMP9P");
assert.equal(amazon?.merchant, "Amazon");
assert.equal(amazon?.title, "Prestige Deluxe Kettle");

const flipkart = fallbackProduct("https://www.flipkart.com/boat-airdopes/p/itm123");
assert.equal(flipkart?.merchant, "Flipkart");
assert.equal(flipkart?.title, "Boat Airdopes");

const zepto = fallbackProduct("https://www.zeptonow.com/pn/mother-dairy-curd/spid/abc");
assert.equal(zepto?.merchant, "Zepto");
assert.equal(zepto?.title, "Mother Dairy Curd");

assert.equal(fallbackProduct("https://www.amazon.in/dp/B07PFFMP9P"), null);
const bareAmazon = "amazon.in/YONEX-Badminton-Racquet-Astrox-Tension/dp/B08WQ2THFG/ref=abc?tag=shop&psc=1";
assert.equal(normalizeProductLink(bareAmazon), "https://amazon.in/YONEX-Badminton-Racquet-Astrox-Tension/dp/B08WQ2THFG/ref=abc");
assert.equal(fallbackProduct(bareAmazon)?.title, "YONEX Badminton Racquet Astrox Tension");
assert.equal(fallbackProduct(bareAmazon)?.merchant, "Amazon");
const apple = fallbackProduct("https://www.apple.com/in/shop/buy-ipad/ipad-pro/13-display-512gb-space-black");
assert.equal(apple?.merchant, "Apple");
assert.equal(apple?.title, "Ipad Pro 13 Display 512gb Space Black");
const lookup = createPinnedLookup("8.8.8.8", 4);
lookup("example.com", { all: true }, (err, addresses) => {
  assert.equal(err, null);
  assert.deepEqual(addresses, [{ address: "8.8.8.8", family: 4 }]);
});
lookup("example.com", (err, address, family) => {
  assert.equal(err, null);
  assert.equal(address, "8.8.8.8");
  assert.equal(family, 4);
});
const nykaa = fallbackProduct("https://www.nykaa.com/minimalist-serum/p/12345");
assert.equal(nykaa?.merchant, "Nykaa");
assert.equal(nykaa?.title, "Minimalist Serum");
assert.equal(looksLikeBlockedPage("Online Shopping India", "<html>"), true);
assert.equal(looksLikeBlockedPage("Linen shirt", "<html><title>Linen shirt</title>"), false);

const titled = parseProductHtml("<html><head><title>Copper pot</title></head></html>", "https://shop.example/pot");
assert.equal(titled.title, "Copper pot");
const colored = parseProductHtml("<html><head><title>13 inch iPad - Space Black</title></head></html>", "https://www.apple.com/in/shop/buy-ipad/ipad-pro");
assert.equal(colored.title, "13 inch iPad - Space Black");
const amazonPage = parseProductHtml(
  `<html><head><title>Buy YONEX Racquet Online at Low Prices in India - Amazon.in</title></head>
   <body><img data-old-hires="https://m.media-amazon.com/images/I/71vN1wh17jL._SL1500_.jpg">
   <script>{"priceAmount":1899.00,"currencySymbol":"₹"}</script></body></html>`,
  "https://www.amazon.in/dp/B08WQ2THFG",
);
assert.equal(amazonPage.title, "YONEX Racquet");
assert.equal(amazonPage.amountRupees, 1899);
assert.equal(amazonPage.imageUrl, "https://m.media-amazon.com/images/I/71vN1wh17jL._SL1500_.jpg");

const started = Date.now();
parseProductHtml(`${"<meta ".repeat(4000)}${"<script ".repeat(4000)}`, "https://shop.example/slow");
assert.ok(Date.now() - started < 500);

console.log("unfurl checks passed");
