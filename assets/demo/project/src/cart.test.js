import { total } from "./cart.js";

test("sums the total", () => {
  expect(total([{ price: 2, qty: 3 }])).toBe(6);
});
