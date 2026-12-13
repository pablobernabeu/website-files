;(function () {
  "use strict";

  function parse(query) {
    // Recognise regex flags so unsupported ones can be reported, while paths
    // such as /tags/r remain ordinary text.
    const parts = /^\/([\s\S]*)\/([dgimsuvy]*)$/i.exec(query.trim());
    if (!parts) return null;

    // Unescaped slashes outside character classes belong to ordinary paths.
    const source = parts[1];
    let inClass = false;
    for (let index = 0; index < source.length; index++) {
      const char = source[index];
      if (char === "\\") {
        index++;
        if (index === source.length) return null;
      } else if (char === "[") {
        inClass = true;
      } else if (char === "]") {
        inClass = false;
      } else if (char === "/" && !inClass) {
        return null;
      }
    }
    return { source: source, flags: parts[2] };
  }

  function run(pattern, rows) {
    let cancel;
    const promise = new Promise(function (resolve, reject) {
      let worker;
      let timer;
      let settled = false;

      function finish(error, matches) {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        if (worker) worker.terminate();
        if (error) reject(error);
        else resolve(matches);
      }

      cancel = function () { finish(new DOMException("Search cancelled.", "AbortError")); };
      if (!pattern.source) {
        finish(new SyntaxError("Enter a pattern between the slashes."));
        return;
      }
      if (pattern.flags !== "" && pattern.flags !== "i") {
        finish(new SyntaxError("Use /pattern/ or /pattern/i. Only the i flag is supported."));
        return;
      }
      if (pattern.source.length > 256) {
        finish(new SyntaxError("Use a regular expression of at most 256 characters."));
        return;
      }

      function unavailable() {
        finish(new Error("Regular expression search is unavailable."));
      }

      // Native matching can take a long time on a hard pattern. Only the
      // worker executes it, so the page can cancel it and keep responding.
      try {
        worker = new Worker(searchRegexWorkerURL);
        worker.onmessage = function (event) {
          if (event.data.invalid) finish(new SyntaxError("Invalid regular expression."));
          else finish(null, event.data.matches);
        };
        worker.onerror = function (event) {
          event.preventDefault();
          unavailable();
        };
        worker.onmessageerror = unavailable;
        timer = setTimeout(function () {
          finish(new Error("That pattern took too long. Try a simpler one."));
        }, 2000);
        worker.postMessage({ pattern: pattern, rows: rows });
      } catch (error) {
        unavailable();
      }
    });
    return { promise: promise, cancel: cancel };
  }

  window.siteRegex = { parse: parse, run: run };
})();
