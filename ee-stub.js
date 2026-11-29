const target = function() { return proxy; };
const proxy = new Proxy(target, {
  get: function(_, prop) { return prop === "esModule" ? false : prop === Symbol.toPrimitive ? () => "" : proxy; },
  apply: function() { return proxy; }
});
module.exports = proxy;
