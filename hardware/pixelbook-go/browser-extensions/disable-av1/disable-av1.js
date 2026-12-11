(() => {
  const isAv1 = (type) => typeof type === "string" && /\bav01\b/i.test(type);

  if (typeof MediaSource !== "undefined" && typeof MediaSource.isTypeSupported === "function") {
    const origIsTypeSupported = MediaSource.isTypeSupported.bind(MediaSource);
    MediaSource.isTypeSupported = (type) => {
      if (isAv1(type)) return false;
      return origIsTypeSupported(type);
    };
  }

  if (typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype.canPlayType) {
    const origCanPlayType = HTMLMediaElement.prototype.canPlayType;
    HTMLMediaElement.prototype.canPlayType = function (type) {
      if (isAv1(type)) return "";
      return origCanPlayType.call(this, type);
    };
  }

  if (typeof navigator !== "undefined" && navigator.mediaCapabilities && typeof navigator.mediaCapabilities.decodingInfo === "function") {
    const origDecodingInfo = navigator.mediaCapabilities.decodingInfo.bind(navigator.mediaCapabilities);
    navigator.mediaCapabilities.decodingInfo = async (config) => {
      const contentType = config && config.video && config.video.contentType;
      if (isAv1(contentType)) {
        return {
          supported: false,
          smooth: false,
          powerEfficient: false,
          keySystemAccess: null,
          configuration: config
        };
      }
      return origDecodingInfo(config);
    };
  }
})();
