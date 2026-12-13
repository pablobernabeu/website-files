/*************************************************
 *  Academic
 *  https://github.com/gcushen/hugo-academic
 *
 *  Core JS functions and initialization.
 **************************************************/

(function ($) {
  // For a visitor who has asked the system to reduce motion, jQuery's animations
  // jump to their end state: the animated scroll after a click on a menu link
  // and the fade of the search overlay. Their callbacks still run.
  if (window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    $.fx.off = true;
  }

  // A `window.location.reload` override used to sit here, guarding against a reload
  // mid-theme-switch. Its flag was only ever raised by the tri-state toggle that the
  // navbar dropdown replaced, so the override had become a pass-through wrapper around
  // a native API. Removed with that toggle; the dropdown handlers never reload.

  // Log theme changes made in another tab.
  window.addEventListener("storage", function (e) {
    if (e.key === "dark_mode") {
      console.log(
        "🎨 Theme storage change detected:",
        e.oldValue,
        "→",
        e.newValue
      );
    }
  });

  /* ---------------------------------------------------------------------------
   * Responsive scrolling for URL hashes.
   * --------------------------------------------------------------------------- */

  // Dynamically get responsive navigation bar height for offsetting Scrollspy.
  function getNavBarHeight() {
    // Return fixed offset to match CSS scroll-margin-top
    return 60;
  }

  /**
   * Responsive hash scrolling.
   * Check for a URL hash as an anchor.
   * If it exists on current page, scroll to it responsively.
   * If `target` argument omitted (e.g. after event), assume it's the window's hash.
   */
  function scrollToAnchor(target) {
    // If `target` is undefined or HashChangeEvent object, set it to window's hash.
    // Decode the hash as browsers can encode non-ASCII characters (e.g. Chinese symbols).
    target =
      typeof target === "undefined" || typeof target === "object"
        ? decodeURIComponent(window.location.hash)
        : target;

    if (typeof target !== "string" || target.length < 2 || target.charAt(0) !== "#") return;

    // Escape special chars from IDs, such as colons found in Markdown footnote links and
    // the dots of pandoc's section ids, before the id is used as a selector at all: an
    // unescaped id ending in "." made jQuery throw, and one with a dot inside matched
    // nothing.
    target = "#" + $.escapeSelector(target.substring(1));

    // If target element exists, scroll to it taking into account fixed navigation bar offset.
    if ($(target).length) {
      let elementOffset = Math.ceil($(target).offset().top - getNavBarHeight()); // Round up to highlight right ID!
      $("body").addClass("scrolling");
      $("html, body").animate(
        {
          scrollTop: elementOffset,
        },
        600,
        function () {
          $("body").removeClass("scrolling");
        }
      );
    } else {
      console.debug("Cannot scroll to target `#" + target + "`. ID not found!");
    }
  }

  // Make Scrollspy responsive.
  function fixScrollspy() {
    let $body = $("body");
    let data = $body.data("bs.scrollspy");
    if (data) {
      data._config.offset = getNavBarHeight();
      $body.data("bs.scrollspy", data);
      $body.scrollspy("refresh");
    }
  }

  // Enhanced navigation highlighting system
  function enhancedNavigationHighlighting() {
    const navLinks = document.querySelectorAll(
      '.navbar-nav .nav-link[href^="#"]'
    );

    if (navLinks.length === 0) {
      console.warn("No navigation links found");
      return;
    }

    // Dynamically extract section IDs from navigation links
    const sectionIds = [];
    navLinks.forEach((link) => {
      const href = link.getAttribute("href");
      if (href && href.startsWith("#") && href.length > 1) {
        const sectionId = href.substring(1);
        if (!sectionIds.includes(sectionId)) {
          sectionIds.push(sectionId);
        }
      }
    });

    const sections = [];

    // Find sections using multiple selectors for each discovered section ID
    sectionIds.forEach((id) => {
      let element =
        document.getElementById(id) ||
        document.querySelector(`section[id="${id}"]`) ||
        document.querySelector(`div[id="${id}"]`) ||
        document.querySelector(`[data-anchor="${id}"]`) ||
        document.querySelector(`.wg-${id}`) ||
        document.querySelector(`[class*="${id}"]`) ||
        document.querySelector(`*[data-section="${id}"]`) ||
        document.querySelector(`.section-${id}`);

      if (element) {
        sections.push(element);
        console.log(`Found section element for: ${id}`, element);
      } else {
        console.warn(`Could not find section element for: ${id}`);
      }
    });

    if (sections.length === 0) {
      console.warn("No sections found for any navigation links");
      return;
    }

    console.log(
      `Navigation highlighting initialized with ${navLinks.length} links and ${sections.length} sections`
    );
    console.log("Discovered section IDs:", sectionIds);

    // Cache section positions for better performance
    let sectionPositions = [];
    function cacheSectionPositions() {
      sectionPositions = sections.map((section) => ({
        element: section,
        top: section.offsetTop,
        bottom: section.offsetTop + section.offsetHeight,
      }));
    }
    cacheSectionPositions();

    function updateActiveNavigation() {
      const scrollPosition = window.scrollY + getNavBarHeight() + 10; // Reduced buffer for more accurate detection
      let activeSection = null;

      // Find the current section with more precise detection using cached positions
      sectionPositions.forEach(({ element, top, bottom }) => {
        // More precise section detection - account for section padding
        if (scrollPosition >= top - 20 && scrollPosition < bottom - 20) {
          activeSection = element;
        }
      });

      // If near the top of the page, highlight the first section
      if (window.scrollY < 100 && sections.length > 0) {
        activeSection = sections[0];
      }

      // Update navigation highlighting
      navLinks.forEach((link) => {
        link.classList.remove("active");

        if (activeSection) {
          const linkHref = link.getAttribute("href");
          const sectionId = "#" + activeSection.id;

          if (linkHref === sectionId) {
            link.classList.add("active");
            console.log(`Activated nav link for section: ${activeSection.id}`);
          }
        }
      });
    }

    // Optimized scroll handler for better performance
    let scrollTimeout;
    function handleScroll() {
      if (scrollTimeout) clearTimeout(scrollTimeout);
      scrollTimeout = setTimeout(updateActiveNavigation, 50); // Slightly longer timeout to reduce lag
    }

    // Initial update
    updateActiveNavigation();

    // Add scroll listener
    window.addEventListener("scroll", handleScroll, { passive: true });

    // Update on resize (navbar height might change and section positions need recalculation)
    let resizeTimeout;
    window.addEventListener(
      "resize",
      () => {
        if (resizeTimeout) clearTimeout(resizeTimeout);
        resizeTimeout = setTimeout(() => {
          cacheSectionPositions(); // Recalculate positions after layout changes
          updateActiveNavigation();
        }, 100);
      },
      { passive: true }
    );

    // Update when hash changes
    window.addEventListener("hashchange", updateActiveNavigation);

    return { updateActiveNavigation, handleScroll };
  }

  // Initialize enhanced navigation highlighting
  let navigationHighlighting = null;

  function initializeEnhancedNavigation() {
    // Clean up existing listeners if any
    if (navigationHighlighting && navigationHighlighting.handleScroll) {
      window.removeEventListener("scroll", navigationHighlighting.handleScroll);
    }

    // Initialize new navigation highlighting
    navigationHighlighting = enhancedNavigationHighlighting();
  }

  function removeSearchQueryFromUrl() {
    if (window.history.replaceState) {
      const url = new URL(window.location.href);
      if (!url.searchParams.has("q")) return;
      url.searchParams.delete("q");
      window.history.replaceState(window.history.state, "", url.href);
    }
  }

  // Check for hash change event and fix responsive offset for hash links (e.g. Markdown footnotes).
  window.addEventListener("hashchange", scrollToAnchor);

  /* ---------------------------------------------------------------------------
   * Add smooth scrolling to all links inside the main navbar.
   * --------------------------------------------------------------------------- */

  $("#navbar-main li.nav-item a.nav-link").on("click", function (event) {
    // Exclude dropdown toggle links (font-size and theme toggles)
    if ($(this).hasClass('js-font-size-toggle') || $(this).hasClass('js-theme-toggle')) {
      return;
    }

    // Exclude search trigger link
    if ($(this).find('.js-search-trigger').length) {
      return;
    }
    
    // Store requested URL hash.
    let hash = this.hash;

    // If we are on a widget page and the navbar link is to a section on the same page.
    if (
      this.pathname === window.location.pathname &&
      hash &&
      $(hash).length &&
      $(".js-widget-page").length > 0
    ) {
      // Prevent default click behavior.
      event.preventDefault();

      // Use jQuery's animate() method for smooth page scrolling.
      // The numerical parameter specifies the time (ms) taken to scroll to the specified hash.
      let elementOffset = Math.ceil($(hash).offset().top - getNavBarHeight()); // Round up to highlight right ID!

      // Uncomment to debug.
      // let scrollTop = $(window).scrollTop();
      // let scrollDelta = (elementOffset - scrollTop);
      // console.debug('Scroll Delta: ' + scrollDelta);

      $("html, body").animate(
        {
          scrollTop: elementOffset,
        },
        800
      );
    }
  });

  /* ---------------------------------------------------------------------------
   * Hide mobile collapsible menu on clicking a link.
   * --------------------------------------------------------------------------- */

  $(document).on("click", ".navbar-collapse.show", function (e) {
    //get the <a> element that was clicked, even if the <span> element that is inside the <a> element is e.target
    let targetElement = $(e.target).is("a")
      ? $(e.target)
      : $(e.target).parent();

    if (
      targetElement.is("a") &&
      targetElement.attr("class") != "dropdown-toggle"
    ) {
      $(this).collapse("hide");
    }
  });

  // Enhanced mobile menu auto-close for navigation links
  $(document).on("click", ".navbar-nav .nav-link", function (e) {
    // Exclude dropdown toggle links and dropdown items
    if ($(this).hasClass('js-font-size-toggle') || 
        $(this).hasClass('js-theme-toggle') ||
        $(this).closest('.dropdown-menu').length > 0) {
      return;
    }
    
    // Close mobile menu when any nav link is clicked (on mobile)
    if (window.innerWidth <= 768) {
      $(".navbar-collapse").collapse("hide");
    }
  });

  /* ---------------------------------------------------------------------------
   * Close mobile menu when scrolling.
   * --------------------------------------------------------------------------- */

  $(window).on("scroll", function () {
    // Close mobile menu when scrolling on mobile/tablet
    if (window.innerWidth <= 991) {
      let $navbarCollapse = $(".navbar-collapse");
      if ($navbarCollapse.hasClass("show")) {
        $navbarCollapse.collapse("hide");
      }
      // Close font-size and theme dropdowns when scrolling on mobile
      $(".font-size-menu, .theme-menu").removeClass("show");
    }
  });

  /* ---------------------------------------------------------------------------
   * Toggle font-size and theme dropdowns on tap (mobile).
   * On desktop, CSS :hover handles this. On mobile, we toggle the .show class.
   * --------------------------------------------------------------------------- */

  $(document).on("click", ".js-font-size-toggle", function (e) {
    if (window.innerWidth <= 991) {
      e.preventDefault();
      e.stopPropagation();
      var $menu = $(this).siblings(".font-size-menu");
      var wasOpen = $menu.hasClass("show");
      // Close all dropdown menus first
      $(".font-size-menu, .theme-menu").removeClass("show");
      if (!wasOpen) {
        $menu.addClass("show");
      }
    }
  });

  $(document).on("click", ".js-theme-toggle", function (e) {
    if (window.innerWidth <= 991) {
      e.preventDefault();
      e.stopPropagation();
      var $menu = $(this).siblings(".theme-menu");
      var wasOpen = $menu.hasClass("show");
      // Close all dropdown menus first
      $(".font-size-menu, .theme-menu").removeClass("show");
      if (!wasOpen) {
        $menu.addClass("show");
      }
    }
  });

  /* ---------------------------------------------------------------------------
   * Close mobile/tablet toggle menu when tapping outside its area.
   * --------------------------------------------------------------------------- */

  $(document).on("click touchstart", function (e) {
    // Only apply on mobile and tablet devices (when toggle menu is used)
    if (window.innerWidth <= 991) {
      let $navbar = $("#navbar-main");
      let $navbarCollapse = $(".navbar-collapse");
      let $navbarToggler = $(".navbar-toggler");

      // Check if navbar is currently open
      if ($navbarCollapse.hasClass("show")) {
        // Check if click/tap was outside navbar area
        // Explicitly exclude the toggler button - it handles its own toggle behavior
        if (
          !$navbar.is(e.target) &&
          !$navbar.has(e.target).length &&
          !$navbarToggler.is(e.target) &&
          !$navbarToggler.has(e.target).length
        ) {
          $navbarCollapse.collapse("hide");
        }
      }
    }
  });

  /* ---------------------------------------------------------------------------
   * Mobile navbar toggle button handler.
   * --------------------------------------------------------------------------- */

  $(document).ready(function() {
    // Ensure Bootstrap collapse is initialized for mobile menu
    $('.navbar-toggler').on('click', function(e) {
      e.stopPropagation();
      const target = $(this).data('target');
      if (target) {
        const $target = $(target);
        // Only open the menu if it's closed, don't close it
        if (!$target.hasClass('show')) {
          $target.collapse('show');
        }
      }
    });
    
    // Close mobile menu when mouse leaves navbar area
    $('.navbar').on('mouseleave', function() {
      const $navbarCollapse = $('.navbar-collapse');
      if ($navbarCollapse.hasClass('show')) {
        $navbarCollapse.collapse('hide');
      }
    });

    // Keyboard, on the widths that have the menu button. Escape closes the open
    // menu and returns focus to its button, and the menu closes when focus moves
    // on from the navbar, so that it never covers the element that has focus.
    $(document).on('keydown', function(e) {
      if (e.key !== 'Escape' || window.innerWidth > 991) return;
      const $menu = $('#navbar-content');
      if ($menu.hasClass('show')) {
        $menu.collapse('hide');
        $('.navbar-toggler').trigger('focus');
      } else if ($menu.hasClass('collapsing') && $('.navbar-toggler').attr('aria-expanded') === 'true') {
        // Still opening: Bootstrap ignores a call to hide until the transition
        // has ended, so the menu is closed as soon as it has.
        $menu.one('shown.bs.collapse', function() {
          $menu.collapse('hide');
          $('.navbar-toggler').trigger('focus');
        });
      }
    });
    $('#navbar-main').on('focusout', function(e) {
      if (window.innerWidth > 991) return;
      if (e.relatedTarget && !this.contains(e.relatedTarget)) {
        $('#navbar-content.show').collapse('hide');
      }
    });
  });

  /* ---------------------------------------------------------------------------
   * Time-based navbar hide/show: Hide after 5s when not at top, show after 2s upscroll or at top.
   * --------------------------------------------------------------------------- */

  (function() {
    const $navbar = $('.navbar');
    let lastScrollTop = 0;
    let scrollDirection = null;
    let upScrollStartTime = 0;
    let timeAtCurrentPosition = 0;
    let lastPositionChangeTime = Date.now();
    
    const UPSCROLL_DURATION_TO_SHOW = 50; // 0.05 seconds of upscroll to show navbar
    const TIME_AT_POSITION_TO_HIDE = 11000; // 11 seconds at position (not scrolling) to hide
    const TOP_THRESHOLD = 50; // Consider "at top" if within 50px
    const MOUSE_TOP_THRESHOLD = 80; // Show navbar when mouse is within 80px of top
    
    function handleNavbarVisibility() {
      const currentScrollTop = window.pageYOffset || document.documentElement.scrollTop;
      const currentTime = Date.now();
      
      // Always show navbar when at top of page
      if (currentScrollTop <= TOP_THRESHOLD) {
        if ($navbar.hasClass('hide-navbar')) {
          $navbar.removeClass('hide-navbar');
        }
        scrollDirection = null;
        upScrollStartTime = 0;
        lastPositionChangeTime = currentTime;
        return;
      }
      
      // Determine scroll direction (no threshold - immediate response)
      let currentDirection = null;
      if (currentScrollTop < lastScrollTop) {
        currentDirection = 'up';
      } else if (currentScrollTop > lastScrollTop) {
        currentDirection = 'down';
        // Reset upscroll timer when scrolling down
        upScrollStartTime = 0;
      }
      
      // If direction changed to up, start timing
      if (currentDirection === 'up' && scrollDirection !== 'up') {
        upScrollStartTime = currentTime;
        scrollDirection = 'up';
      } else if (currentDirection === 'down') {
        scrollDirection = 'down';
      }
      
      // Check if user has been scrolling up for threshold time
      if (scrollDirection === 'up' && upScrollStartTime > 0) {
        const upScrollDuration = currentTime - upScrollStartTime;
        if (upScrollDuration >= UPSCROLL_DURATION_TO_SHOW) {
          // Show navbar after 2 seconds of upward scrolling
          if ($navbar.hasClass('hide-navbar')) {
            $navbar.removeClass('hide-navbar');
          }
        }
      }
      
      // Check if position hasn't changed (not scrolling)
      if (Math.abs(currentScrollTop - lastScrollTop) < 1) {
        timeAtCurrentPosition = currentTime - lastPositionChangeTime;
      } else {
        lastPositionChangeTime = currentTime;
        timeAtCurrentPosition = 0;
      }
      
      // Hide navbar after 5 seconds of no scrolling (when not at top)
      if (timeAtCurrentPosition >= TIME_AT_POSITION_TO_HIDE && currentScrollTop > TOP_THRESHOLD) {
        if (!$navbar.hasClass('hide-navbar')) {
          $navbar.addClass('hide-navbar');
        }
      }
      
      lastScrollTop = currentScrollTop;
    }
    
    // Use passive scroll listener for better performance
    let scrollTimeout;
    window.addEventListener('scroll', function() {
      if (scrollTimeout) {
        clearTimeout(scrollTimeout);
      }
      scrollTimeout = setTimeout(handleNavbarVisibility, 50);
    }, { passive: true });
    
    // Show navbar when mouse is near the top of the screen
    window.addEventListener('mousemove', function(e) {
      if (e.clientY <= MOUSE_TOP_THRESHOLD) {
        if ($navbar.hasClass('hide-navbar')) {
          $navbar.removeClass('hide-navbar');
          // Reset the timer so navbar stays visible for at least 11 seconds
          lastPositionChangeTime = Date.now();
          timeAtCurrentPosition = 0;
        }
      }
    }, { passive: true });
    
    // Also check periodically for the 5-second hide timer
    setInterval(handleNavbarVisibility, 1000);
  })();

  /* ---------------------------------------------------------------------------
   * Filter publications.
   * --------------------------------------------------------------------------- */

  function initPublicationFilters() {
    const $grid = $("#container-publications");
    if (!$grid.length) return;
    const search = document.querySelector(".filter-search");
    const year = document.querySelector('.pub-filters[data-filter-group="year"]');
    const type = document.querySelector(".pubtype-select");
    if (!search || !year || !type) return;

    const reset = document.getElementById("pub-reset-filters");
    const status = document.getElementById("pub-filter-status");
    const publications = Array.from($grid[0].querySelectorAll(".isotope-item"));
    const typePrefix = ".pubtype-";

    if (typeof $.fn.isotope === "function") {
      $grid.isotope({
        itemSelector: ".isotope-item",
        percentPosition: true,
        // Rapid filter changes can interrupt a fade before Isotope hides the row.
        transitionDuration: 0,
        masonry: {
          columnWidth: ".grid-sizer",
        },
      });
    }
    // site_js.html supplies a no-op if the library could not be downloaded.
    const useIsotope = Boolean($grid.data("isotope"));

    function normalizeFilterText(text) {
      const folded = text.normalize ? text.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : text;
      return folded.toLowerCase();
    }

    function showMatches(matching, active, errorMessage) {
      if (useIsotope) {
        $grid.isotope({ filter: function () { return matching.has(this); } });
      } else {
        publications.forEach(function (publication) {
          publication.hidden = !matching.has(publication);
        });
      }

      if (status) {
        const count = matching.size;
        const message = errorMessage || (count === 0 && active
          ? "No publications match these filters."
          : count + (count === 1 ? " publication" : " publications"));
        if (status.textContent !== message) status.textContent = message;
      }
    }

    let pendingRegex;

    function cancelPendingRegex() {
      if (!pendingRegex) return;
      pendingRegex.cancel();
      pendingRegex = null;
    }

    function applyFilters() {
      cancelPendingRegex();
      search.removeAttribute("aria-invalid");

      const pattern = window.siteRegex && window.siteRegex.parse(search.value.trim());
      const terms = pattern ? [] : normalizeFilterText(search.value).trim().split(/\s+/).filter(Boolean);
      const selector = [year.value, type.value].filter(value => value !== "*").join("");
      const candidates = selector ? publications.filter(publication => publication.matches(selector)) : publications;
      const active = Boolean(pattern || terms.length || selector);
      if (reset) reset.style.visibility = active ? "visible" : "hidden";

      if (pattern) {
        const task = window.siteRegex.run(pattern, candidates.map(publication => [publication.textContent.trim()]));
        pendingRegex = task;
        task.promise.then(function (matches) {
          if (pendingRegex !== task) return;
          pendingRegex = null;
          showMatches(new Set(matches.map(match => candidates[match.row])), active);
        }, function (error) {
          if (pendingRegex !== task) return;
          pendingRegex = null;
          if (error.name === "AbortError") return;
          if (error.name === "SyntaxError") search.setAttribute("aria-invalid", "true");
          showMatches(new Set(candidates), active, error.message);
        });
        return;
      }

      const matching = new Set(candidates.filter(function (publication) {
        if (!terms.length) return true;
        const text = normalizeFilterText(publication.textContent);
        return terms.every(term => text.includes(term));
      }));
      showMatches(matching, active);
    }

    // Publication-type badges link here with a numeric fragment, such as #4.
    function applyHashFilter() {
      const value = typePrefix + window.location.hash.slice(1);
      type.value = Array.from(type.options).some(option => option.value === value) ? value : "*";
      applyFilters();
    }

    let searchTimer;
    search.addEventListener("input", function () {
      cancelPendingRegex();
      clearTimeout(searchTimer);
      searchTimer = setTimeout(applyFilters, 100);
    });
    year.addEventListener("change", applyFilters);
    type.addEventListener("change", function () {
      if (type.value !== "*" || /^#\d+$/.test(window.location.hash)) {
        window.location.hash = type.value === "*" ? "" : type.value.slice(typePrefix.length);
      }
      applyFilters();
    });
    window.addEventListener("hashchange", applyHashFilter);

    const skipLink = document.querySelector('.skip-link[href="#main-content"]');
    const skipTarget = document.getElementById("main-content");
    if (skipLink && skipTarget) {
      skipLink.addEventListener("click", function (event) {
        if (type.value === "*" || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
        // Keep the URL's publication filter while moving focus past navigation.
        event.preventDefault();
        skipTarget.focus({ preventScroll: true });
        scrollToAnchor("#main-content");
      });
    }

    if (reset) {
      reset.addEventListener("click", function () {
        clearTimeout(searchTimer);
        search.value = "";
        year.value = "*";
        type.value = "*";
        if (/^#\d+$/.test(window.location.hash)) {
          history.replaceState(history.state, "", window.location.pathname + window.location.search);
        }
        if (document.activeElement === reset) search.focus({ preventScroll: true });
        applyFilters();
      });
    }

    applyHashFilter();
  }

  initPublicationFilters();

  /* ---------------------------------------------------------------------------
   * Google Maps or OpenStreetMap via Leaflet.
   * --------------------------------------------------------------------------- */

  function initMap() {
    if ($("#map").length) {
      let map_provider = $("#map-provider").val();
      let lat = $("#map-lat").val();
      let lng = $("#map-lng").val();
      let zoom = parseInt($("#map-zoom").val());
      let address = $("#map-dir").val();
      let api_key = $("#map-api-key").val();

      if (map_provider == 1) {
        let map = new GMaps({
          div: "#map",
          lat: lat,
          lng: lng,
          zoom: zoom,
          zoomControl: true,
          zoomControlOpt: {
            style: "SMALL",
            position: "TOP_LEFT",
          },
          panControl: false,
          streetViewControl: false,
          mapTypeControl: false,
          overviewMapControl: false,
          scrollwheel: true,
          draggable: true,
        });

        map.addMarker({
          lat: lat,
          lng: lng,
          click: function (e) {
            let url =
              "https://www.google.com/maps/place/" +
              encodeURIComponent(address) +
              "/@" +
              lat +
              "," +
              lng +
              "/";
            window.open(url, "_blank");
          },
          title: address,
        });
      } else {
        let map = new L.map("map").setView([lat, lng], zoom);
        if (map_provider == 3 && api_key.length) {
          L.tileLayer(
            "https://api.tiles.mapbox.com/v4/{id}/{z}/{x}/{y}.png?access_token={accessToken}",
            {
              attribution:
                'Map data &copy; <a href="http://openstreetmap.org">OpenStreetMap</a> contributors, <a href="http://creativecommons.org/licenses/by-sa/2.0/">CC-BY-SA</a>, Imagery © <a href="http://mapbox.com">Mapbox</a>',
              maxZoom: 18,
              id: "mapbox.streets",
              accessToken: api_key,
            }
          ).addTo(map);
        } else {
          L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
            maxZoom: 19,
            attribution:
              '&copy; <a href="http://www.openstreetmap.org/copyright">OpenStreetMap</a>',
          }).addTo(map);
        }
        let marker = L.marker([lat, lng]).addTo(map);
        let url =
          lat +
          "," +
          lng +
          "#map=" +
          zoom +
          "/" +
          lat +
          "/" +
          lng +
          "&layers=N";
        marker.bindPopup(
          address +
            '<p><a href="https://www.openstreetmap.org/directions?engine=osrm_car&route=' +
            url +
            '">Routing via OpenStreetMap</a></p>'
        );
      }
    }
  }

  /* ---------------------------------------------------------------------------
   * GitHub API.
   * --------------------------------------------------------------------------- */

  function printLatestRelease(selector, repo) {
    $.getJSON("https://api.github.com/repos/" + repo + "/tags")
      .done(function (json) {
        let release = json[0];
        $(selector).append(" " + release.name);
      })
      .fail(function (jqxhr, textStatus, error) {
        let err = textStatus + ", " + error;
        console.log("Request Failed: " + err);
      });
  }

  /* ---------------------------------------------------------------------------
   * Toggle search dialog.
   * --------------------------------------------------------------------------- */

  function toggleSearchDialog() {
    if ($("body").hasClass("searching")) {
      // Clear search query and hide search modal.
      $("[id=search-query]").blur();
      $("body").removeClass("searching compensate-for-scrollbar");

      // Remove the search query from the URL.
      removeSearchQueryFromUrl();

      // Prevent fixed positioned elements (e.g. navbar) moving due to scrollbars.
      $("#fancybox-style-noscroll").remove();
    } else {
      // Prevent fixed positioned elements (e.g. navbar) moving due to scrollbars.
      if (
        !$("#fancybox-style-noscroll").length &&
        document.body.scrollHeight > window.innerHeight
      ) {
        $("head").append(
          '<style id="fancybox-style-noscroll">.compensate-for-scrollbar{margin-right:' +
            (window.innerWidth - document.documentElement.clientWidth) +
            "px;}</style>"
        );
        $("body").addClass("compensate-for-scrollbar");
      }

      // Show search modal.
      $("body").addClass("searching");
      $(".search-results")
        .css({ opacity: 0, visibility: "visible" })
        .animate({ opacity: 1 }, 200);
      $("#search-query").focus();
    }
  }

  // The overlay is opened and closed from more than one place (toggleSearchDialog
  // above and academic-search.js), and they agree only on the `searching` class
  // on <body>. Watching that class keeps what follows true whichever of them
  // acts. A closed overlay is hidden, because toggleSearchDialog leaves an inline
  // `visibility: visible` that would keep its controls in the tab order.
  // Focus goes back to where it was before the overlay opened (unless it had already
  // left for the page itself, as after a click on plain text), without scrolling to
  // it, and while the overlay is open Tab and Shift+Tab cycle through its controls.
  function manageSearchOverlayFocus() {
    const overlay = document.querySelector(".search-results");
    if (!overlay || !window.MutationObserver) return;
    let isOpen = document.body.classList.contains("searching");
    let lastFocusOutside = null;

    document.addEventListener("focusin", function (e) {
      if (!overlay.contains(e.target)) lastFocusOutside = e.target;
    });
    document.addEventListener("focusout", function (e) {
      if (!overlay.contains(e.target) && !e.relatedTarget) lastFocusOutside = null;
    });

    new MutationObserver(function () {
      const nowOpen = document.body.classList.contains("searching");
      if (nowOpen === isOpen) return;
      isOpen = nowOpen;
      if (nowOpen) return;
      overlay.style.visibility = "hidden";
      const focusLost = !document.activeElement || document.activeElement === document.body ||
        overlay.contains(document.activeElement);
      if (focusLost && lastFocusOutside && document.contains(lastFocusOutside)) {
        // On small screens the menu that held the search link has collapsed by
        // now, so the menu button takes focus in its place.
        const target = lastFocusOutside.getClientRects().length
          ? lastFocusOutside
          : document.querySelector(".navbar-toggler");
        if (target) target.focus({ preventScroll: true });
      }
    }).observe(document.body, { attributes: true, attributeFilter: ["class"] });

    overlay.addEventListener("keydown", function (e) {
      if (e.key !== "Tab" || !isOpen) return;
      const focusable = Array.prototype.filter.call(
        overlay.querySelectorAll("a[href], button, input, [tabindex]:not([tabindex='-1'])"),
        function (el) { return el.offsetWidth > 0 || el.offsetHeight > 0; }
      );
      if (!focusable.length) return;
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
    });
  }

  /* ---------------------------------------------------------------------------
   * Change Theme Mode (0: Day, 1: Night, 2: Auto).
   * --------------------------------------------------------------------------- */

  function canChangeTheme() {
    // If the theme changer component is present, then user is allowed to change the theme variation.
    // The navbar renders `.js-theme-toggle`, the trigger for a dropdown holding explicit
    // Light and Dark items (partials/navbar.html). `.js-dark-toggle` was the older
    // single-button control; it is still matched so either markup keeps working.
    return $(".js-theme-toggle, .js-dark-toggle").length;
  }

  function getThemeMode() {
    return parseInt(localStorage.getItem("dark_mode") || 2);
  }

  // The tri-state cycle (Light -> Dark -> Auto) that used to live here was driven by
  // the single `.js-dark-toggle` button. That button is gone: the navbar dropdown now
  // sets mode 0 or 1 outright, in the `.js-set-theme-*` handlers further down. Auto
  // (mode 2) survives as the state of a visitor who has not chosen yet, and is still
  // resolved by getThemeVariation() and followed by the OS-preference listener.

  function getThemeVariation() {
    if (!canChangeTheme()) {
      return isSiteThemeDark; // Use the site's default theme variation based on `light` in the theme file.
    }
    let currentThemeMode = getThemeMode();
    let isDarkTheme;
    switch (currentThemeMode) {
      case 0:
        isDarkTheme = 0;
        break;
      case 1:
        isDarkTheme = 1;
        break;
      default:
        if (localStorage.getItem("dark_mode") === null) {
          // The visitor has never touched the switcher. The pre-paint script in
          // layouts/partials/custom_head.html resolves that to light, so match it:
          // if the two disagree, an OS-dark machine gets a page whose body is light
          // while this file believes it is dark.
          isDarkTheme = 0;
        } else if (window.matchMedia("(prefers-color-scheme: dark)").matches) {
          // The visitor prefers dark themes and switching to the dark variation is allowed by admin.
          isDarkTheme = 1;
        } else if (window.matchMedia("(prefers-color-scheme: light)").matches) {
          // The visitor prefers light themes and switching to the dark variation is allowed by admin.
          isDarkTheme = 0;
        } else {
          isDarkTheme = isSiteThemeDark; // Use the site's default theme variation based on `light` in the theme file.
        }
        break;
    }
    return isDarkTheme;
  }

  /**
   * Force reset animation colors after theme switch to prevent color persistence
   */
  function resetAnimationColors() {
    // Remove and re-add animation classes to force color recalculation
    const animatedElements = document.querySelectorAll(".visible");
    animatedElements.forEach((element) => {
      // Temporarily remove the class
      element.classList.remove("visible");
      // Force a reflow to ensure the removal takes effect
      element.offsetHeight;
      // Re-add the class to trigger fresh color calculation
      element.classList.add("visible");
    });

    // Inline colours are left alone, so that a switch of theme keeps the topic
    // colours of the tag cloud (which static/js/tag-cloud-network.js repaints for
    // the new theme), the colour of the 'Expand' labels of folded code and any
    // colour written in a post or a publication. The reveal animations write no
    // inline colour.

    // Force recalculation of CSS custom properties
    const root = document.documentElement;
    const computedStyle = getComputedStyle(root);

    // Trigger a style recalculation by temporarily modifying and restoring a property
    const currentDisplay = root.style.display;
    root.style.display = "none";
    root.offsetHeight; // Trigger reflow
    root.style.display = currentDisplay;
  }

  /**
   * Render theme variation (day or night).
   *
   * Mermaid is deliberately left alone here. Diagrams render once, with Mermaid's
   * own default (light) palette, and the dark theme is handled purely in CSS -- see
   * the `body.dark .mermaid` rules in layouts/partials/custom_head.html, which
   * lighten the connectors that would otherwise vanish against a dark background.
   * Re-running `mermaid.initialize()` on a theme switch used to force a page reload,
   * and running it on load would restyle every diagram out from under those rules.
   *
   * @param {number|boolean} isDarkTheme - 0/false for day, 1/true for night.
   * @param {boolean} init
   * @returns {undefined}
   */
  function renderThemeVariation(isDarkTheme, init = false) {
    // getThemeVariation() can fall back to `isSiteThemeDark`, which is a boolean,
    // and the branches below compare strictly against 0 and 1. Without this, a
    // boolean matches neither and the whole function silently does nothing.
    isDarkTheme = Number(isDarkTheme);

    // Is code highlighting enabled in site config?
    // On `init` the pre-paint script in custom_head.html has already selected the
    // matching stylesheet, so re-applying it here is a no-op; it matters on a switch.
    const codeHlEnabled = $("link[title=hl-light]").length > 0;
    const codeHlLight = $("link[title=hl-light]")[0];
    const codeHlDark = $("link[title=hl-dark]")[0];

    // Check if re-render required.
    if (!init) {
      // If request to render light when light variation already rendered, return.
      // If request to render dark when dark variation already rendered, return.
      if (
        (isDarkTheme === 0 && !$("body").hasClass("dark")) ||
        (isDarkTheme === 1 && $("body").hasClass("dark"))
      ) {
        return;
      }
    }

    if (isDarkTheme === 0) {
      if (!init) {
        // Only fade in the page when changing the theme variation.
        $("body")
          .css({ opacity: 0, visibility: "visible" })
          .animate({ opacity: 1 }, 500);
      }
      $("body").removeClass("dark");
      // On a page that loaded dark, the pre-paint script in custom_head.html also
      // marked <html>, with data-theme and an inline navy background that fills the
      // window below a short page. Both have to go, or the navy stays under the page.
      const root = document.documentElement;
      root.removeAttribute("data-theme");
      root.style.backgroundColor = "";
      root.style.color = "";
      if (codeHlEnabled) {
        codeHlLight.disabled = false;
        codeHlDark.disabled = true;
      }

      // Reset animation colors after theme switch (with delay to ensure DOM is updated)
      if (!init) {
        setTimeout(() => resetAnimationColors(), 200);
      }
    } else if (isDarkTheme === 1) {
      if (!init) {
        // Only fade in the page when changing the theme variation.
        $("body")
          .css({ opacity: 0, visibility: "visible" })
          .animate({ opacity: 1 }, 500);
      }
      $("body").addClass("dark");
      // Mark <html> as the pre-paint script does for a page that loads dark.
      const root = document.documentElement;
      root.setAttribute("data-theme", "dark");
      root.style.backgroundColor = "#0f172a";
      root.style.color = "#e2e8f0";
      if (codeHlEnabled) {
        codeHlLight.disabled = true;
        codeHlDark.disabled = false;
      }

      // Reset animation colors after theme switch (with delay to ensure DOM is updated)
      if (!init) {
        setTimeout(() => resetAnimationColors(), 200);
      }
    }
  }

  function initThemeVariation() {
    // The navbar's theme control is a dropdown with explicit Light and Dark items
    // behind a fixed "adjust" icon, so there is no icon state to synchronise here;
    // the old code mutated `.js-dark-toggle i`, which the navbar no longer renders.
    // Render the day or night theme.
    let isDarkTheme = getThemeVariation();
    console.info(
      "Initialize theme variation to " + (isDarkTheme ? "Dark" : "Light") + "."
    );
    renderThemeVariation(isDarkTheme, true);
  }

  /* ---------------------------------------------------------------------------
   * Normalize Bootstrap Carousel Slide Heights.
   * --------------------------------------------------------------------------- */

  function normalizeCarouselSlideHeights() {
    $(".carousel").each(function () {
      // Get carousel slides.
      let items = $(".carousel-item", this);
      // Reset all slide heights.
      items.css("min-height", 0);
      // Normalize all slide heights.
      let maxHeight = Math.max.apply(
        null,
        items
          .map(function () {
            return $(this).outerHeight();
          })
          .get()
      );
      items.css("min-height", maxHeight + "px");
    });
  }

  /* ---------------------------------------------------------------------------
   * Fix Hugo's Goldmark output and Mermaid code blocks.
   * --------------------------------------------------------------------------- */

  /**
   * Fix Hugo's Goldmark output.
   */
  function fixHugoOutput() {
    // Fix Goldmark table of contents.
    // - Must be performed prior to initializing ScrollSpy.
    $("#TableOfContents").addClass("nav flex-column");
    $("#TableOfContents li").addClass("nav-item");
    $("#TableOfContents li a").addClass("nav-link");

    // Fix Goldmark task lists (remove bullet points).
    $("input[type='checkbox'][disabled]").parents("ul").addClass("task-list");
  }

  /**
   * Fix Mermaid.js clash with Highlight.js.
   * Refactor Mermaid code blocks as divs to prevent Highlight parsing them and enable Mermaid to parse them.
   */
  function fixMermaid() {
    let mermaids = [];
    [].push.apply(
      mermaids,
      document.getElementsByClassName("language-mermaid")
    );
    for (let i = 0; i < mermaids.length; i++) {
      $(mermaids[i]).unwrap("pre"); // Remove <pre> wrapper.
      $(mermaids[i]).replaceWith(function () {
        // Convert <code> block to <div> and add `mermaid` class so that Mermaid will parse it.
        return $("<div />").append($(this).contents()).addClass("mermaid");
      });
    }
  }

  /* ---------------------------------------------------------------------------
   * On document ready.
   * --------------------------------------------------------------------------- */

  $(document).ready(function () {
    fixHugoOutput();
    fixMermaid();

    // Initialise code highlighting if enabled for this page.
    // Note: this block should be processed after the Mermaid code-->div conversion.
    if (code_highlighting) {
      hljs.initHighlighting();
    }

    // Initialize theme variation.
    initThemeVariation();

    // The menu lists only the other theme, so the item just chosen is hidden at
    // once and keyboard focus would fall to the page. It goes back to the menu's
    // button instead. A click with the mouse (detail above 0) leaves focus alone,
    // since on the button it would hold the desktop menu open (:focus-within)
    // after the pointer has left.
    function refocusThemeToggle(e, item) {
      if (e.detail !== 0) return;
      const toggle = $(item).closest(".theme-dropdown").find(".js-theme-toggle")[0];
      if (toggle) toggle.focus({ preventScroll: true });
    }

    // Light theme button - set to light mode specifically
    $(document).on("click", ".js-set-theme-light", function (e) {
      e.preventDefault();
      e.stopPropagation();
      
      // Save current scroll position
      const savedScrollY = window.pageYOffset || document.documentElement.scrollTop;
      const savedScrollX = window.pageXOffset || document.documentElement.scrollLeft;
      
      localStorage.setItem("dark_mode", "0");
      renderThemeVariation(0);
      
      // Restore scroll position multiple times to ensure it sticks
      const restoreScroll = () => {
        window.scrollTo(savedScrollX, savedScrollY);
      };
      setTimeout(restoreScroll, 0);
      setTimeout(restoreScroll, 50);
      setTimeout(restoreScroll, 100);
      setTimeout(restoreScroll, 250);
      setTimeout(restoreScroll, 500);
      setTimeout(restoreScroll, 600);
      
      // Close dropdown menu
      $(".theme-menu").removeClass("show");
      refocusThemeToggle(e, this);
      return false;
    });

    // Dark theme button - set to dark mode specifically
    $(document).on("click", ".js-set-theme-dark", function (e) {
      e.preventDefault();
      e.stopPropagation();
      
      // Save current scroll position
      const savedScrollY = window.pageYOffset || document.documentElement.scrollTop;
      const savedScrollX = window.pageXOffset || document.documentElement.scrollLeft;
      
      localStorage.setItem("dark_mode", "1");
      renderThemeVariation(1);
      
      // Restore scroll position multiple times to ensure it sticks
      const restoreScroll = () => {
        window.scrollTo(savedScrollX, savedScrollY);
      };
      setTimeout(restoreScroll, 0);
      setTimeout(restoreScroll, 50);
      setTimeout(restoreScroll, 100);
      setTimeout(restoreScroll, 250);
      setTimeout(restoreScroll, 500);
      setTimeout(restoreScroll, 600);
      
      // Close dropdown menu
      $(".theme-menu").removeClass("show");
      refocusThemeToggle(e, this);
      return false;
    });

    manageSearchOverlayFocus();

    // Search trigger from menu
    $(document).on("click", ".js-search-trigger", function (e) {
      e.preventDefault();
      e.stopPropagation();
      toggleSearchDialog();
    });

    // Search uses links with button roles, so Space activates them as well as Enter.
    const searchButtons = "#navbar-main a.js-search-trigger[role='button'], #search a.js-search[role='button']";
    $(document).on("keydown keyup", searchButtons, function (e) {
      if (e.key !== " " || e.altKey || e.ctrlKey || e.metaKey) return;
      e.preventDefault();
      if (e.type === "keyup") this.click();
    });

    // On search icon click toggle search dialog (close button inside modal).
    $(document).on("click", ".js-search", function (e) {
      e.preventDefault();
      toggleSearchDialog();
    });

    // Close search modal when clicking outside the content area (on margins).
    $(document).on("click", ".search-results", function (e) {
      if (e.target === this && $("body").hasClass("searching")) {
        toggleSearchDialog();
      }
    });

    // Keyboard shortcuts for search.
    $(document).on("keydown", function (e) {
      if (e.which == 27) {
        // `Esc` key pressed.
        if ($("body").hasClass("searching")) {
          toggleSearchDialog();
        }
      } else if (
        e.which == 191 &&
        e.shiftKey == false &&
        !$("input,textarea").is(":focus")
      ) {
        // `/` key pressed outside of text input.
        e.preventDefault();
        toggleSearchDialog();
      }
    });

    // The text-size and theme menus open by hover and :focus-within on desktop
    // (custom.scss) and by the `show` class on small screens (the tap handlers
    // above). The buttons' aria-expanded follows what is displayed, so that a
    // screen reader does not announce a collapsed control beside an open menu.
    // This is the only code that sets aria-expanded on these two buttons.
    $(".js-font-size-toggle, .js-theme-toggle").each(function () {
      const toggle = this;
      const dropdown = toggle.closest(".dropdown");
      const menu = dropdown && dropdown.querySelector(".dropdown-menu");
      if (!menu) return;
      const update = function () {
        const style = window.getComputedStyle(menu);
        const open = style.display !== "none" && style.visibility !== "hidden";
        toggle.setAttribute("aria-expanded", open ? "true" : "false");
      };
      ["focusin", "mouseenter", "click"].forEach(function (type) {
        dropdown.addEventListener(type, update);
      });
      ["focusout", "mouseleave"].forEach(function (type) {
        dropdown.addEventListener(type, function () {
          window.setTimeout(update, 0);
        });
      });
      new MutationObserver(update).observe(menu, { attributes: true, attributeFilter: ["class"] });
    });

    // Live update of day/night mode on system preferences update (no refresh required).
    // Note: since we listen only for *dark* events, we won't detect other scheme changes such as light to no-preference.
    const darkModeMediaQuery = window.matchMedia(
      "(prefers-color-scheme: dark)"
    );
    darkModeMediaQuery.addListener((e) => {
      if (!canChangeTheme()) {
        // Changing theme variation is not allowed by admin.
        return;
      }
      const darkModeOn = e.matches;
      console.log(
        `OS dark mode preference changed to ${darkModeOn ? "🌒 on" : "☀️ off"}.`
      );
      // Only auto mode follows the OS; an explicit Light or Dark choice wins.
      if (getThemeMode() !== 2) {
        return;
      }
      // Defer to getThemeVariation() rather than repeating its rules, so this
      // listener cannot drift from what a page load would have decided -- including
      // the "visitor has never chosen, so stay light" case.
      renderThemeVariation(getThemeVariation());
    });
  });

  /* ---------------------------------------------------------------------------
   * On window loaded.
   * --------------------------------------------------------------------------- */

  $(window).on("load", function () {
    // Filter projects.
    $(".projects-container").each(function (index, container) {
      let $container = $(container);
      let $section = $container.closest("section");
      let layout;
      if ($section.find(".isotope").hasClass("js-layout-row")) {
        layout = "fitRows";
      } else {
        layout = "masonry";
      }

      $container.imagesLoaded(function () {
        // Initialize Isotope after all images have loaded.
        $container.isotope({
          itemSelector: ".isotope-item",
          layoutMode: layout,
          masonry: {
            gutter: 20,
          },
          filter: $section.find(".default-project-filter").text(),
        });

        // Filter items when filter link is clicked.
        $section.find(".project-filters a").click(function () {
          let selector = $(this).attr("data-filter");
          $container.isotope({ filter: selector });
          $(this)
            .removeClass("active")
            .addClass("active")
            .siblings()
            .removeClass("active all");
          return false;
        });

        // If window hash is set, scroll to hash.
        // Placing this within `imagesLoaded` prevents scrolling to the wrong location due to dynamic image loading
        // affecting page layout and position of the target anchor ID.
        // Note: If there are multiple project widgets on a page, ideally only perform this once after images
        // from *all* project widgets have finished loading.
        if (window.location.hash) {
          scrollToAnchor();
        }
      });
    });

    // Scroll to top of page.
    $(".back-to-top").click(function (event) {
      event.preventDefault();
      const link = this;
      const fromKeyboard = event.originalEvent && event.originalEvent.detail === 0;
      $("html, body").animate(
        {
          scrollTop: 0,
        },
        800,
        function () {
          // A publication type is stored in the archive's fragment.
          const publicationType = $(".pubtype-select").val();
          if (publicationType !== `.pubtype-${window.location.hash.slice(1)}`) {
            window.location.hash = "";
          }
          if (fromKeyboard && document.activeElement === link) {
            document.body.focus({ preventScroll: true });
          }
        }
      );
    });

    // Load citation modal on 'Cite' click.
    let citationRequest;
    const citationCopyFeedback = new Map();
    $(".js-cite-modal").click(function (e) {
      e.preventDefault();
      let filename = $(this).attr("data-filename");
      let modal = $("#modal");
      if (citationRequest) citationRequest.abort();
      for (const reset of citationCopyFeedback.values()) reset();
      const code = modal.find(".modal-body code")[0];
      const copy = modal.find(".js-copy-cite").removeAttr("href").attr("aria-disabled", "true");
      const download = modal.find(".js-download-cite").removeAttr("href").attr("aria-disabled", "true");
      code.textContent = "";
      $("#modal-error").empty();
      const apa = this.nextElementSibling;
      const hasApa = !!(apa && apa.matches("template.cite-apa"));
      const apaText = modal.find(".cite-apa-text")[0];
      apaText.innerHTML = hasApa ? apa.innerHTML : "";
      modal.find(".cite-apa-block, .js-copy-apa").prop("hidden", !hasApa);
      modal.find(".js-copy-cite-label").text(hasApa ? "Copy BibTeX" : "Copy");
      $("#modal-status").text("");
      citationRequest = $.ajax({ url: filename, dataType: "text" })
        .done(function (response) {
          const bibtex = (response || "").trim();
          if (!bibtex) return;
          code.textContent = bibtex;
          copy.attr("href", "#").removeAttr("aria-disabled");
          download.attr("href", filename).removeAttr("aria-disabled");
        })
        .fail(function (xhr, status) {
          if (status !== "abort") {
            $("#modal-error").text("Error: " + xhr.status + " " + xhr.statusText);
          }
        });
      // Bootstrap gives focus back to the opener only for dialogs opened through
      // data-toggle, so it is done here, or focus would fall to <body> on closing.
      // The view is also put back where it was when the dialog opened, in case
      // focus has strayed onto the page behind it and the browser has scrolled
      // there before Bootstrap brought it back.
      const opener = this;
      const left = window.pageXOffset;
      const top = window.pageYOffset;
      modal.one("hidden.bs.modal", function () {
        window.scrollTo({ left: left, top: top, behavior: "auto" });
        if (document.contains(opener)) opener.focus({ preventScroll: true });
      });
      modal.modal("show");
    });

    // Tab and Shift+Tab go round the dialog's own controls, so that focus does
    // not touch the page behind it at either end.
    $("#modal").on("keydown", function (e) {
      if (e.key !== "Tab") return;
      const stops = $(this).find("a[href], button").filter(":visible");
      if (!stops.length) return;
      const first = stops[0];
      const last = stops[stops.length - 1];
      const at = document.activeElement;
      if (e.shiftKey && (at === this || at === first)) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && at === last) {
        e.preventDefault();
        first.focus();
      }
    });

    // Close modal on ESC key press
    $(document).keydown(function (e) {
      if (e.key === "Escape") {
        // Check if the ESC key is pressed
        $("#modal").modal("hide");
      }
    });

    // Close modal when clicking outside of it
    $(document).on('click', function (e) {
      if ($(e.target).closest('#modal .modal-content').length === 0 && 
          $(e.target).closest('.js-cite-modal').length === 0 &&
          $('#modal').hasClass('show')) {
        $("#modal").modal("hide");
      }
    });

    // The dialog's Copy buttons put plain text on the clipboard: the BibTeX, or the
    // APA reference with its DOI written out. The button says 'Copied!' for a moment,
    // as in the related references, and a status line tells screen readers.
    function copyCitationText(button, text, what) {
      const request = citationRequest;
      const done = () => {
        if (request !== citationRequest || !$("#modal").hasClass("show")) return;
        const previous = citationCopyFeedback.get(button);
        if (previous) previous();
        const label = button.innerHTML;
        button.innerHTML = '<i class="fas fa-check"></i> Copied!';
        $("#modal-status").text(what + " copied to the clipboard");
        const reset = () => {
          clearTimeout(timer);
          button.innerHTML = label;
          citationCopyFeedback.delete(button);
        };
        const timer = setTimeout(reset, 1500);
        citationCopyFeedback.set(button, reset);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(done, () => {});
        return;
      }
      const area = document.createElement("textarea");
      area.value = text;
      area.style.cssText = "position:fixed;opacity:0";
      document.body.appendChild(area);
      area.select();
      try {
        if (document.execCommand("copy")) done();
      } catch (err) {
        /* The text stays in the dialog to be selected by hand. */
      }
      area.remove();
    }

    $(".js-copy-cite").click(function (e) {
      e.preventDefault();
      // Copy feedback replaces the clicked label before outside clicks are checked.
      e.stopPropagation();
      const code = document.querySelector("#modal .modal-body code");
      const text = code.textContent.trim();
      if (text) copyCitationText(this, text, "BibTeX");
    });

    $(".js-copy-apa").click(function (e) {
      e.preventDefault();
      e.stopPropagation();
      const text = document.querySelector("#modal .cite-apa-text").textContent;
      copyCitationText(this, text.replace(/\s+/g, " ").trim(), "APA reference");
    });

    // Initialise Google Maps if necessary.
    initMap();

    // Print latest version of GitHub projects.
    let githubReleaseSelector = ".js-github-release";
    if ($(githubReleaseSelector).length > 0)
      printLatestRelease(
        githubReleaseSelector,
        $(githubReleaseSelector).data("repo")
      );

  });

  // Normalize Bootstrap carousel slide heights.
  $(window).on("load resize orientationchange", normalizeCarouselSlideHeights);

  // Automatic main menu dropdowns on mouse over.
  $("body").on("mouseenter mouseleave", ".dropdown", function (e) {
    // Exclude the text-size and theme dropdowns, which CSS opens on desktop and
    // the tap handlers above open on small screens.
    if ($(this).hasClass('theme-dropdown') || $(this).find('.font-size-menu').length > 0) {
      return;
    }
    
    var dropdown = $(e.target).closest(".dropdown");
    var menu = $(".dropdown-menu", dropdown);
    dropdown.addClass("show");
    menu.addClass("show");
    setTimeout(function () {
      dropdown[dropdown.is(":hover") ? "addClass" : "removeClass"]("show");
      menu[dropdown.is(":hover") ? "addClass" : "removeClass"]("show");
    }, 300);

    // Re-initialize Scrollspy with dynamic navbar height offset.
    fixScrollspy();

    if (window.location.hash) {
      // When accessing homepage from another page and `#top` hash is set, show top of page (no hash).
      if (window.location.hash == "#top") {
        window.location.hash = "";
      } else if (!$(".projects-container").length) {
        // If URL contains a hash and there are no dynamically loaded images on the page,
        // immediately scroll to target ID taking into account responsive offset.
        // Otherwise, wait for `imagesLoaded()` to complete before scrolling to hash to prevent scrolling to wrong
        // location.
        scrollToAnchor();
      }
    }

    // Call `fixScrollspy` when window is resized.
    let resizeTimer;
    $(window).resize(function () {
      clearTimeout(resizeTimer);
      resizeTimer = setTimeout(fixScrollspy, 200);
    });
  });

  /* ---------------------------------------------------------------------------
   * Enable a hovering tooltip
   * --------------------------------------------------------------------------- */

  $(document).ready(function () {
    $('[data-toggle="tooltip1"]').tooltip();
  });

  // On scroll and only in desktop view, highlight section headings, tags in articles, bio info (name, title, email, socials), and the tag cloud at the bottom of the site. This work depends on CSS code in custom.scss, and JS code in academic.js.

  // Make scroll animations responsive to viewport changes
  let scrollAnimationsInitialized = false;
  let scrollEventListeners = [];

  function initializeScrollAnimations() {
    // Clean up existing event listeners
    scrollEventListeners.forEach((listener) => {
      window.removeEventListener(listener.type, listener.handler);
    });
    scrollEventListeners = [];

    // Initialize scroll animations for desktop view
    if (window.innerWidth > 999) {
      function setupScrollAnimations() {
        const sectionHeading = document.querySelectorAll(
          "div.col-12.col-lg-4.section-heading"
        );
        const sectionHeadingH1 = document.querySelectorAll(
          "div.col-12.col-lg-4.section-heading > h1"
        );
        const articleTags = document.querySelectorAll(
          "div.article-container.pt-3 > div.btn-links.mb-3 > a:link"
        );
        const fullText = document.querySelectorAll(
          "#top > div.pub > div > a > button"
        );
        const citationButton = document.querySelectorAll(
          "div.btn-links.mb-3 > button"
        );
        const buttonH3 = document.querySelectorAll("button > h3");
        const portraitInfo = document.querySelectorAll(".portrait-title > h3");
        const icons = document.querySelectorAll(".social-icon");
        const cloudTags = document.querySelectorAll(".tag-cloud > a:link");

        function revealOnScroll(elements, delayFactor = 0) {
          const triggerBottom = window.innerHeight / 1.05;
          elements.forEach((el, index) => {
            // Skip already visible elements to avoid unnecessary getBoundingClientRect() calls
            if (el.classList.contains("visible")) return;

            const elTop = el.getBoundingClientRect().top;
            // Show elements that are in view or have already passed the trigger point
            if (elTop < triggerBottom) {
              // Use requestAnimationFrame for smoother, immediate updates instead of setTimeout
              if (delayFactor === 0) {
                el.classList.add("visible");
              } else {
                // Only use minimal delays for specific elements
                setTimeout(() => {
                  el.classList.add("visible");
                }, Math.min(index * delayFactor, 50)); // Cap max delay at 50ms
              }
            }
          });
        }

        function checkAllElementsOnLoad(elements, delayFactor = 0) {
          const triggerBottom = window.innerHeight / 1.05;
          elements.forEach((el, index) => {
            // Skip already visible elements to avoid unnecessary getBoundingClientRect() calls
            if (el.classList.contains("visible")) return;

            const rect = el.getBoundingClientRect();
            // Show elements that are currently visible or above the viewport
            if (rect.top < triggerBottom || rect.bottom < 0) {
              // Use requestAnimationFrame for smoother, immediate updates instead of setTimeout
              if (delayFactor === 0) {
                el.classList.add("visible");
              } else {
                // Only use minimal delays for specific elements
                setTimeout(() => {
                  el.classList.add("visible");
                }, Math.min(index * delayFactor, 50)); // Cap max delay at 50ms
              }
            }
          });
        }

        function checkElements(isInitialLoad = false) {
          if (isInitialLoad) {
            // On initial load or hash change, check all elements including those already above viewport
            // Reduced delays for faster page responsiveness
            checkAllElementsOnLoad(sectionHeading);
            checkAllElementsOnLoad(sectionHeadingH1);
            checkAllElementsOnLoad(articleTags, 1); // Reduced from 5
            checkAllElementsOnLoad(fullText);
            checkAllElementsOnLoad(citationButton);
            checkAllElementsOnLoad(buttonH3);
            checkAllElementsOnLoad(portraitInfo, 2); // Reduced from 30
            checkAllElementsOnLoad(icons, 3); // Reduced from 90
            checkAllElementsOnLoad(cloudTags);
          } else {
            // Regular scroll behavior - minimal delays for instant feedback
            revealOnScroll(sectionHeading);
            revealOnScroll(sectionHeadingH1);
            revealOnScroll(articleTags, 1); // Reduced from 5
            revealOnScroll(fullText);
            revealOnScroll(citationButton);
            revealOnScroll(buttonH3);
            revealOnScroll(portraitInfo, 2); // Reduced from 30
            revealOnScroll(icons, 3); // Reduced from 90
            revealOnScroll(cloudTags);
          }
        }

        // Create event handlers with throttling for better performance
        let scrollTimeout;
        const scrollHandler = () => {
          // Throttle scroll events to run at most every 50ms for faster responsiveness
          if (scrollTimeout) return;
          scrollTimeout = setTimeout(() => {
            checkElements(false);
            scrollTimeout = null;
          }, 50); // Reduced from 100ms for faster response
        };

        const resizeHandler = () => {
          // When resizing, reinitialize animations
          setTimeout(() => {
            initializeScrollAnimations();
          }, 100);
        };
        const hashChangeHandler = () => {
          // Immediate response to hash changes for faster navigation
          setTimeout(() => checkElements(true), 0);
        };
        const loadHandler = () => {
          // Quick initial load
          setTimeout(() => checkElements(true), 50);
        };

        // Bind to scroll with passive listener for better performance
        window.addEventListener("scroll", scrollHandler, { passive: true });
        scrollEventListeners.push({ type: "scroll", handler: scrollHandler });

        // Also trigger on resize and when fragment identifiers change (e.g., #section)
        window.addEventListener("resize", resizeHandler);
        scrollEventListeners.push({ type: "resize", handler: resizeHandler });

        window.addEventListener("hashchange", hashChangeHandler);
        scrollEventListeners.push({
          type: "hashchange",
          handler: hashChangeHandler,
        });

        // Ensure check runs after all content (e.g., images) is fully loaded
        window.addEventListener("load", loadHandler);
        scrollEventListeners.push({ type: "load", handler: loadHandler });

        // Initial check - this handles both initial load and resize from mobile to desktop
        checkElements(true);
      }

      // Check if DOM is already loaded
      if (document.readyState === "loading") {
        // DOM is still loading, wait for it
        document.addEventListener("DOMContentLoaded", setupScrollAnimations);
      } else {
        // DOM is already loaded, run immediately
        setupScrollAnimations();
      }

      scrollAnimationsInitialized = true;
    } else {
      // For mobile/tablet screens, enable scroll animations with optimized performance
      function setupMobileScrollAnimations() {
        const sectionHeading = document.querySelectorAll(
          "div.col-12.col-lg-4.section-heading"
        );
        const sectionHeadingH1 = document.querySelectorAll(
          "div.col-12.col-lg-4.section-heading > h1"
        );
        const articleTags = document.querySelectorAll(
          "div.article-container.pt-3 > div.btn-links.mb-3 > a:link"
        );
        const fullText = document.querySelectorAll(
          "#top > div.pub > div > a > button"
        );
        const citationButton = document.querySelectorAll(
          "div.btn-links.mb-3 > button"
        );
        const buttonH3 = document.querySelectorAll("button > h3");
        const portraitInfo = document.querySelectorAll(".portrait-title > h3");
        const icons = document.querySelectorAll(".social-icon");
        const cloudTags = document.querySelectorAll(".tag-cloud > a:link");

        // Mobile-optimized reveal function with throttling
        let ticking = false;
        function revealOnScrollMobile() {
          if (!ticking) {
            requestAnimationFrame(() => {
              const triggerBottom = window.innerHeight / 1.15; // More generous trigger for earlier animation
              const triggerTop = -50; // Allow elements to animate when scrolling up

              // Function to check and animate elements
              function animateVisible(elements, delayFactor = 0) {
                elements.forEach((el, index) => {
                  if (!el.classList.contains("visible")) {
                    const rect = el.getBoundingClientRect();

                    // Trigger if element is coming into view from below OR from above
                    if (
                      (rect.top < triggerBottom && rect.top > triggerTop) ||
                      (rect.bottom > triggerTop &&
                        rect.bottom < window.innerHeight)
                    ) {
                      // Immediate visibility for elements with no delay, minimal delays otherwise
                      if (delayFactor === 0) {
                        el.classList.add("visible");
                      } else {
                        setTimeout(() => {
                          el.classList.add("visible");
                        }, Math.min(index * delayFactor, 30)); // Cap at 30ms for mobile
                      }
                    }
                  }
                });
              }

              // Animate different element groups with minimal delays for instant feel
              animateVisible(sectionHeading);
              animateVisible(sectionHeadingH1);
              animateVisible(articleTags, 1);
              animateVisible(fullText);
              animateVisible(citationButton);
              animateVisible(buttonH3);
              animateVisible(portraitInfo, 1); // Reduced from 5
              animateVisible(icons, 2); // Reduced from 10
              animateVisible(cloudTags, 1); // Reduced from 3

              ticking = false;
            });
          }
          ticking = true;
        }

        // Throttled scroll event handler
        const mobileScrollHandler = () => revealOnScrollMobile();

        // Initial check for elements already in view - faster for instant feedback
        setTimeout(() => revealOnScrollMobile(), 10);

        // Add scroll listener
        window.addEventListener("scroll", mobileScrollHandler, {
          passive: true,
        });
        scrollEventListeners.push({
          type: "scroll",
          handler: mobileScrollHandler,
        });
      }

      // Setup mobile animations
      if (document.readyState === "loading") {
        document.addEventListener(
          "DOMContentLoaded",
          setupMobileScrollAnimations
        );
      } else {
        setupMobileScrollAnimations();
      }

      scrollAnimationsInitialized = true;
    }

    // Tells the watchdog in layouts/partials/custom_head.html that the elements
    // hidden under html.js-reveal now have a handler to reveal them. Not reached
    // if the set-up above throws, in which case the watchdog shows them.
    window.revealOnScrollReady = true;
  }

  // Initialize scroll animations on DOM ready
  document.addEventListener("DOMContentLoaded", initializeScrollAnimations);

  // Re-initialize on window resize to handle mobile/desktop transitions
  window.addEventListener("resize", () => {
    setTimeout(initializeScrollAnimations, 100);
  });

  // CARDS FOR IMAGES

  document.addEventListener("DOMContentLoaded", function () {
    const imageModal = document.getElementById("myModal");
    const images = document.querySelectorAll(".imageContainer img"); // Main article images
    const modalImageWrapper = document.querySelector(
      ".imageModal-content-wrapper"
    ); // Wrapper for modal images
    const prev = document.querySelector(".prev"); // Previous arrow
    const next = document.querySelector(".next"); // Next arrow
    const imageClose = document.querySelector(".imageClose"); // Close button
    let currentIndex = 0;
    let modalImages = [];

    if (
      !imageModal ||
      !modalImageWrapper ||
      !prev ||
      !next ||
      !imageClose ||
      images.length === 0
    ) {
      return;
    }

    // Function to create modal images only once
    function initializeModalImages() {
      if (modalImages.length === 0) {
        // Check if modal images are already initialized
        images.forEach((img) => {
          const modalImg = document.createElement("img");
          modalImg.alt = img.alt;
          modalImg.classList.add("imageModal-content");
          modalImg.style.display = "none"; // Hide all modal images initially
          modalImageWrapper.appendChild(modalImg);
          modalImages.push(modalImg); // Push to modalImages array
        });
      }
    }

    // The modal shows a photo at full resolution. Where the page shows a
    // display-size copy, the original is named in data-full; otherwise the page's
    // own image is the original. An original can weigh a megabyte or more, so a
    // modal image only gets its source when it is about to be shown, rather than
    // the whole gallery downloading the first time the modal opens.
    function loadModalImage(index) {
      const modalImg = modalImages[index];
      if (!modalImg.hasAttribute("src")) {
        modalImg.src = images[index].dataset.full || images[index].src;
      }
    }

    // Function to display the clicked image in the modal. The neighbours on either
    // side are fetched as well, so that stepping through does not wait on them.
    function showImage(index) {
      currentIndex = index;
      const count = modalImages.length;
      loadModalImage(currentIndex);
      loadModalImage((currentIndex + 1) % count);
      loadModalImage((currentIndex - 1 + count) % count);
      modalImages.forEach((img) => {
        img.style.display = "none"; // Hide all images
      });
      modalImages[currentIndex].style.display = "block"; // Show the current image
    }

    // Open modal and display clicked image
    images.forEach((img, index) => {
      img.addEventListener("click", () => {
        initializeModalImages(); // Initialize the modal images only once
        imageModal.style.display = "block"; // Show modal
        showImage(index); // Display the clicked image
      });
    });

    // Close modal
    imageClose.onclick = function () {
      imageModal.style.display = "none";
    };

    // Close modal on ESC key
    window.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        imageModal.style.display = "none";
      }
    });

    // Navigation for next and previous images. The guards matter because the swipe
    // handlers below call these directly, and modalImages stays empty until the
    // modal has been opened once; the modulo would then yield NaN.
    next.onclick = function () {
      if (!modalImages.length) return;
      currentIndex = (currentIndex + 1) % modalImages.length; // Wrap around to first image
      showImage(currentIndex);
    };

    prev.onclick = function () {
      if (!modalImages.length) return;
      currentIndex =
        (currentIndex - 1 + modalImages.length) % modalImages.length; // Wrap around to last image
      showImage(currentIndex);
    };

    // Arrow key navigation, only while the modal is open, so the arrow keys keep
    // scrolling the page the rest of the time.
    window.addEventListener("keydown", (e) => {
      if (imageModal.style.display !== "block") return;
      if (e.key === "ArrowRight") {
        next.click();
      } else if (e.key === "ArrowLeft") {
        prev.click();
      }
    });

    // Swipe gestures for mobile devices
    let startX = 0;
    let endX = 0;

    modalImageWrapper.addEventListener("touchstart", (e) => {
      startX = e.touches[0].clientX;
    });

    modalImageWrapper.addEventListener("touchend", (e) => {
      endX = e.changedTouches[0].clientX;

      if (startX > endX + 50) {
        next.click(); // Swipe left to move to next image
      } else if (startX < endX - 50) {
        prev.click(); // Swipe right to move to previous image
      }
    });
  });

  document.addEventListener("click", function (event) {
    let target = event.target.closest("#player-toolbar-left-actions > a");
    if (target) {
      event.preventDefault();
      let url = target.getAttribute("href") || target.dataset.href;
      if (url) window.open(url, "_blank", "noopener,noreferrer");
    }
  });

  // A 'Show script' button (on the gesture-processing post) loads a file from
  // GitHub into the page through emgithub on its first press, and shows or hides it
  // after that, so the file is fetched once. aria-expanded tells screen readers
  // which state the button is in.
  document.querySelectorAll(".script-container .toggle-script").forEach((button, i) => {
    const wrapper = button.closest(".script-container").querySelector(".script-wrapper");
    if (!wrapper) return;
    if (!wrapper.id) wrapper.id = "script-wrapper-" + (i + 1);
    button.type = "button";
    button.setAttribute("aria-expanded", "false");
    button.setAttribute("aria-controls", wrapper.id);
  });

  document.addEventListener("click", function (event) {
    const button = event.target.closest(".toggle-script");
    if (!button) return;
    const container = button.closest(".script-container");
    const wrapper = container && container.querySelector(".script-wrapper");
    if (!wrapper) return;
    const open = button.getAttribute("aria-expanded") !== "true";
    let embed = wrapper.querySelector(".toggle-github-embed");
    if (open && !embed) {
      embed = document.createElement("div");
      embed.className = "toggle-github-embed";
      const script = document.createElement("script");
      script.src = container.dataset.src;
      embed.appendChild(script);
      wrapper.appendChild(embed);
    }
    if (embed) embed.hidden = !open;
    button.setAttribute("aria-expanded", open ? "true" : "false");
    button.textContent = open ? "Hide script" : "Show script";
  });

  // Fold code chunks. Chunks start open, unless the post or software page opts into
  // starting them closed with `code_folding: hide` in its front matter, which its
  // layout exposes as data-code-folding="hide" on the body. A chunk of more than 80
  // lines starts closed on any page: open, it would fill several screens, and its
  // 'Expand' line and the 'Show all code' button are one press away.

  const codeChunks = [];

  // knitr starts every line of printed output with a comment marker, `#>` or its
  // default `##`, so that output pasted back into R together with its code does
  // nothing. On this site, output sits in a block of its own, whose border and label
  // already say what it is, and the marker only gets in the way of copying it: JSON
  // copied from an output block would not parse. The marker is therefore removed
  // from a block marked as output, when every line carries the same one. The text
  // is edited where it lies, which keeps any highlighting. Should a marker span two
  // highlighted tokens, the block is left as plain text, without the markers.
  function stripOutputMarkers(pre) {
    const code = pre.querySelector(":scope > code") || pre;
    const lines = code.textContent.split("\n");
    const marker = ["#>", "##"].find(
      (m) =>
        lines.some((line) => line.startsWith(m)) &&
        lines.every((line) => line === "" || line === m || line.startsWith(m + " "))
    );
    if (!marker) return;

    const plain = lines
      .map((line) => (line.startsWith(marker) ? line.slice(marker.length).replace(/^ /, "") : line))
      .join("\n");
    const walker = document.createTreeWalker(code, NodeFilter.SHOW_TEXT);
    let lineStart = true;
    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
      const text = node.nodeValue;
      let kept = "";
      for (let i = 0; i < text.length; i++) {
        if (lineStart && text.startsWith(marker, i)) {
          i += marker.length;
          if (text[i] === " ") i += 1;
          if (i >= text.length) break;
        }
        kept += text[i];
        lineStart = text[i] === "\n";
      }
      node.nodeValue = kept;
    }
    if (code.textContent !== plain) code.textContent = plain;
  }

  function styleCodeFoldSummary(summary, open) {
    if (open) {
      summary.textContent = "Collapse";
      summary.style.fontWeight = "normal";
      summary.style.fontSize = "90%";
      // Theme-dependent (custom.scss), as darkgrey reached only 2.35:1 on white.
      summary.style.color = "var(--code-fold-collapse, #6b6b6b)";
    } else {
      summary.textContent = "Expand";
      summary.style.fontWeight = "bold";
      summary.style.fontSize = "103%";
      // Theme-dependent (custom.scss), because no single teal reaches 4.5:1 on
      // both the white and the dark page background.
      summary.style.color = "var(--code-fold-expand, #237A69)";
    }
  }

  document
    .querySelectorAll(
      `
    pre[class]:not(.emgithub-container pre):not(.mermaid),
    pre > code[class]:not(.emgithub-container code):not(.mermaid > code)
  `
    )
    .forEach((el) => {
      const d = document.createElement("details");
      const summary = document.createElement("summary");

      const pre = el.tagName === "CODE" ? el.parentNode : el;
      const lines = pre.textContent.replace(/\n$/, "").split("\n").length;
      d.open = !el.closest('[data-code-folding="hide"]') && lines <= 80;
      styleCodeFoldSummary(summary, d.open);

      d.addEventListener("toggle", () => {
        styleCodeFoldSummary(summary, d.open);
      });

      d.appendChild(summary);
      pre.before(d);
      d.append(pre);
      codeChunks.push(d);

      // Mark a knitr chunk and the output blocks printed after it, so that
      // custom.scss can tell them apart by border and label and hold each output
      // close to its code. knitr writes an output block as a <pre> with no class,
      // and a chunk that prints a result and then a warning writes two in a row. A
      // block that interleaves printed lines (prefixed #>) with its code, as reprex
      // and `collapse = TRUE` write it, is both at once and is left unmarked.
      if (pre.matches(".r, .python") && !/^#>/m.test(pre.textContent)) {
        pre.dataset.chunk = "input";
        let out = d.nextElementSibling;
        while (out && out.tagName === "PRE" && !out.hasAttribute("class")) {
          out.dataset.chunk = "output";
          stripOutputMarkers(out);
          out = out.nextElementSibling;
        }
      }
    });

  // The output of sessionInfo() ends several posts, where it records the versions of
  // R and its packages for anyone repeating the analysis. It is folded behind a line
  // naming it, in the look of the Contents list, so that it no longer takes a screen
  // or two before the end of the post. The print handler below opens it.
  document.querySelectorAll('.article-style pre[data-chunk="output"]').forEach((pre) => {
    const version = /^R version (\S+)/.exec(pre.textContent.trim());
    if (!version) return;
    const d = document.createElement("details");
    d.className = "session-info";
    const summary = document.createElement("summary");
    summary.textContent = "R session information (R " + version[1] + ")";
    d.appendChild(summary);
    pre.before(d);
    d.append(pre);
  });

  // A post with two or more code chunks gets one button, just before the first of
  // them, that opens or closes them all. Its label says what a press will do: "Show
  // all code" while any chunk is closed, and "Hide all code" once none is. A chunk
  // fires "toggle" however it opens or closes, whether from its own summary, from
  // this button, from the print handler below or from a script in the post itself,
  // so the label is worked out afresh on every toggle rather than tracked. A chunk
  // here is a <details> made above that still holds its <pre>. The post and software
  // layouts write data-code-folding on every body and nothing else does, which keeps
  // the button to those pages. The wrapper takes no height (custom.scss), so nothing
  // moves.
  //
  // Some posts hold a long listing in a fixed-height box that scrolls on its own, and
  // a first chunk inside one would take the button with it, as though it belonged to
  // that listing alone and not to the whole post. The button then goes before the
  // outermost such box, on a line of its own, as there is no summary line there to
  // lie over.
  document.querySelectorAll(".article-style[data-code-folding]").forEach((body) => {
    const chunks = codeChunks.filter(
      (d) => body.contains(d) && d.querySelector(":scope > pre")
    );
    if (chunks.length < 2) return;

    const wrapper = document.createElement("div");
    wrapper.className = "code-fold-all";
    const button = document.createElement("button");
    button.type = "button";
    wrapper.appendChild(button);

    const anyClosed = () => chunks.some((d) => !d.open);
    const label = () => {
      button.textContent = anyClosed() ? "Show all code" : "Hide all code";
    };

    button.addEventListener("click", () => {
      const open = anyClosed();
      chunks.forEach((d) => {
        d.open = open;
      });
      label();
    });
    chunks.forEach((d) => d.addEventListener("toggle", label));

    let anchor = chunks[0];
    for (let el = anchor.parentElement; el !== body; el = el.parentElement) {
      const style = getComputedStyle(el);
      if (style.overflowX !== "visible" || style.overflowY !== "visible") anchor = el;
    }
    if (anchor !== chunks[0]) wrapper.classList.add("is-own-line");

    label();
    anchor.before(wrapper);
  });

  // Printing. Folded code chunks and other folds (details.fold) print open, and the
  // page prints in the light theme, because the dark theme's pale text would be close
  // to invisible on paper, where browsers leave out backgrounds by default.
  // renderThemeVariation(_, true) switches without the fade and without storing a
  // choice, and the pre-paint script in custom_head.html also marks <html> as dark,
  // so that is undone and put back too.
  // Links fade their colour over 0.6s, and a print taken at the switch caught them
  // still pale, so .is-printing suspends every transition until the page is back.
  let restoreAfterPrint = null;

  window.addEventListener("beforeprint", function () {
    if (restoreAfterPrint) return;
    const folded = Array.prototype.filter.call(
      document.querySelectorAll(".article-style details:not([open]), details.fold:not([open])"),
      function (d) { return d.classList.contains("fold") || d.querySelector(":scope > pre"); }
    );
    folded.forEach(function (d) { d.open = true; });

    const root = document.documentElement;
    root.classList.add("is-printing");
    const wasDark = document.body.classList.contains("dark");
    const rootTheme = root.getAttribute("data-theme");
    const rootStyle = root.getAttribute("style");
    if (wasDark) {
      renderThemeVariation(0, true);
      root.removeAttribute("data-theme");
      root.removeAttribute("style");
    }

    restoreAfterPrint = function () {
      folded.forEach(function (d) { d.open = false; });
      if (wasDark) {
        renderThemeVariation(1, true);
        if (rootTheme !== null) root.setAttribute("data-theme", rootTheme);
        if (rootStyle !== null) root.setAttribute("style", rootStyle);
      }
      requestAnimationFrame(function () {
        root.classList.remove("is-printing");
      });
    };
  });

  window.addEventListener("afterprint", function () {
    if (!restoreAfterPrint) return;
    restoreAfterPrint();
    restoreAfterPrint = null;
  });

  // Only summaries that exceed the collapsed height need a fade or an expand
  // affordance. In particular, short software abstracts should remain wholly
  // visible instead of having the overlay drawn across their only line. Until a
  // summary is marked here as .is-collapsible or .is-short, custom.scss already
  // shows it collapsed, so that it does not paint at full length first. Neither
  // the collapsed height cap nor the classes change scrollHeight, so every summary
  // is measured before any class is written, which costs a single layout.
  const homeAbstractSelector =
    "#publication .media-body .article-style, #software .media-body .article-style, #blog .media-body .article-style";

  function refreshHomeAbstractCollapsing() {
    const measured = $(homeAbstractSelector)
      .filter(function () {
        return !$(this).closest(".media-body").hasClass("is-expanded");
      })
      .map(function () {
        const fontSize = parseFloat(window.getComputedStyle(this).fontSize);
        const collapsedHeight = fontSize * 3.6;
        return { el: this, hasOverflow: this.scrollHeight > collapsedHeight + 2 };
      })
      .get();

    measured.forEach(function (item) {
      $(item.el)
        .toggleClass("is-collapsible", item.hasOverflow)
        .toggleClass("is-short", !item.hasOverflow);
      // A summary that expands on click also gets a real button after it, hidden
      // until it has keyboard focus. The summary itself stays text, since some hold
      // links of their own.
      const $button = $(item.el).next(".home-abstract-expand");
      if (item.hasOverflow && !$button.length) {
        $(item.el).after(
          $("<button>", {
            type: "button",
            class: "home-abstract-expand sr-only sr-only-focusable",
            text: "Expand summary",
          })
        );
      } else if (!item.hasOverflow) {
        $button.remove();
      }
    });
  }

  $(document).ready(refreshHomeAbstractCollapsing);

  let homeAbstractResizeTimer;
  $(window).on("resize", function () {
    window.clearTimeout(homeAbstractResizeTimer);
    homeAbstractResizeTimer = window.setTimeout(
      refreshHomeAbstractCollapsing,
      150
    );
  });

  // Collapsible abstracts on home page - click to expand.
  $(document).on(
    "click",
    "#publication .media-body .article-style.is-collapsible, #software .media-body .article-style.is-collapsible, #blog .media-body .article-style.is-collapsible",
    function (e) {
      const $abstract = $(this);
      const $mediaBody = $abstract.closest(".media-body");

      // Check if already expanded
      if ($mediaBody.hasClass("is-expanded")) {
        return;
      }

      // Mark as expanded
      $mediaBody.addClass("is-expanded");
      $abstract.removeClass("is-collapsible");
      $abstract.next(".home-abstract-expand").remove();

      // Add "View complete content" button after expansion
      const $title = $mediaBody.find(".article-title a");
      const pageUrl = $title.attr("href");

      if (pageUrl && !$abstract.next(".view-complete-content-btn").length) {
        const $viewCompleteContentBtn = $("<a>", {
          href: pageUrl,
          class: "view-complete-content-btn",
          html: '<i class="fas fa-plus"></i> View complete content',
        });

        $abstract.after($viewCompleteContentBtn);
      }
    }
  );

  // A video or slide deck is a link showing a picture kept on this site until it
  // is pressed: the home page's videos, and those media-facades.html writes on other
  // pages. Pressing it, by click or with Enter, puts the player in its place, with
  // the link's size and margins. A click meant to open a new tab or window is left to
  // the browser, and the Lancaster talk, whose channel does not allow it to be
  // embedded, stays a link. On the home page the video's entry then returns to one
  // column (.is-playing), so the player plays at full width.
  document.addEventListener("click", function (event) {
    const link = event.target.closest("a.video-placeholder:not(.video-placeholder-external)");
    if (!link || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) {
      return;
    }
    let src = link.getAttribute("data-embed");
    if (!src) {
      const id = new URL(link.href).searchParams.get("v");
      if (!id) return;
      src = "https://www.youtube-nocookie.com/embed/" + encodeURIComponent(id) + "?autoplay=1";
    }
    event.preventDefault();
    const player = document.createElement("iframe");
    player.src = src;
    player.title = (link.getAttribute("aria-label") || "Play video: YouTube")
      .replace(/^Play video: /, "Video: ")
      .replace(/^View slides: /, "Slides: ");
    player.style.cssText = link.style.cssText;
    player.style.display = window.getComputedStyle(link).display;
    if (!link.classList.contains("slides-placeholder")) player.style.border = "0";
    player.setAttribute("allow", "autoplay; encrypted-media; picture-in-picture; fullscreen");
    player.setAttribute("allowfullscreen", "");
    player.setAttribute("referrerpolicy", "strict-origin-when-cross-origin");
    const entry = link.closest(".multimedia-entry");
    if (entry) entry.classList.add("is-playing");
    link.replaceWith(player);
    player.focus();
  });

  // A podcast episode is a link until pressed (media-facades.html); pressing it,
  // by click or with Enter, puts Apple's player in its place. A click meant to
  // open a new tab or window is left to the browser.
  $(document).on("click", "a.podcast-placeholder", function (e) {
    if (e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
    e.preventDefault();
    const player = document.createElement("iframe");
    player.src = this.href.replace("https://podcasts.apple.com/", "https://embed.podcasts.apple.com/");
    player.title = "Podcast episode: " + this.getAttribute("data-title");
    player.height = "175";
    player.className = "podcast-player";
    player.setAttribute("allow", "autoplay *; encrypted-media *; fullscreen *; clipboard-write");
    player.setAttribute("sandbox", "allow-forms allow-popups allow-same-origin allow-scripts allow-storage-access-by-user-activation allow-top-navigation-by-user-activation");
    this.replaceWith(player);
    player.focus();
  });

  // The keyboard's way in: expanding removes the button, so focus moves on to the
  // "View complete content" link that takes its place.
  $(document).on("click", ".home-abstract-expand", function () {
    const $abstract = $(this).prev(".article-style.is-collapsible");
    $abstract.trigger("click");
    const $link = $abstract.next(".view-complete-content-btn");
    if ($link.length) $link[0].focus();
  });

  // Document Viewer Controls
  $(document).ready(function () {
    // Zoom functionality for PDFs
    $(".doc-zoom-in, .doc-zoom-out").on("click", function (e) {
      e.preventDefault();
      const $toolbar = $(this).closest(".document-viewer-toolbar");
      const $iframe = $toolbar.siblings("iframe");
      const isPDF = $toolbar.data("is-pdf");

      if (isPDF && $iframe.length) {
        // For PDFs, try to manipulate the iframe content
        try {
          const iframeDoc =
            $iframe[0].contentDocument || $iframe[0].contentWindow.document;
          const currentZoom = parseFloat(iframeDoc.body.style.zoom || 1);
          const zoomDelta = $(this).hasClass("doc-zoom-in") ? 0.1 : -0.1;
          const newZoom = Math.max(0.5, Math.min(3, currentZoom + zoomDelta));
          iframeDoc.body.style.zoom = newZoom;
          console.log("Zoom level:", newZoom);
        } catch (err) {
          // Cross-origin restriction - open in new tab instead
          console.log("Cannot zoom embedded PDF, opening in new tab");
          const url = $toolbar.data("doc-url");
          window.open(url, "_blank");
        }
      }
    });

    // Print functionality
    $(".doc-print").on("click", function (e) {
      e.preventDefault();
      const $toolbar = $(this).closest(".document-viewer-toolbar");
      const $iframe = $toolbar.siblings("iframe");
      const docUrl = $toolbar.data("doc-url");

      // Try to print the iframe content
      try {
        if ($iframe.length && $iframe[0].contentWindow) {
          $iframe[0].contentWindow.print();
          console.log("Printing document");
        } else {
          throw new Error("Cannot access iframe");
        }
      } catch (err) {
        // If iframe print fails, open in new window for printing
        console.log("Cannot print embedded document, opening in new window");
        const printWindow = window.open(docUrl, "_blank");
        if (printWindow) {
          printWindow.onload = function () {
            printWindow.print();
          };
        }
      }
    });

    console.log("Document viewer controls initialized");
  });

  // Robust collapsible functionality - works with unlimited sections
  $(document).ready(function () {
    console.log("Setting up collapsible sections...");

    // Handle multimedia-summary click to expand (matches pub-abstract style)
    $(document).on("click", ".multimedia-summary", function (e) {
      const $summary = $(this);
      
      // Check if already expanded
      if ($summary.hasClass("is-expanded")) {
        return;
      }

      // Get the full height and expand
      const fullHeight = this.scrollHeight;
      $summary.css({
        "max-height": fullHeight + "px",
      });

      // Mark as expanded
      $summary.addClass("is-expanded");
    });

    // A collapsed podcast summary shows its first lines only, yet the links in the
    // rest of it would still take Tab presses, landing out of sight. While it is
    // collapsed they leave the tab order, and a button after it, hidden until it
    // has keyboard focus as on the home page's other summaries, expands it and
    // moves focus to its start. Whatever expands or collapses a summary (a click,
    // the button or the 'Expand all' button above the list) only switches
    // .is-expanded, and the observer keeps the links and the button in step.
    const multimediaSummaries = document.querySelectorAll(".multimedia-summary");

    function syncMultimediaSummary(summary) {
      const collapsed = !summary.classList.contains("is-expanded") &&
        summary.scrollHeight > summary.clientHeight + 2;
      summary.querySelectorAll("a[href]").forEach(function (link) {
        if (collapsed) {
          link.setAttribute("tabindex", "-1");
        } else {
          link.removeAttribute("tabindex");
        }
      });
      const next = summary.nextElementSibling;
      const button = next && next.classList.contains("multimedia-summary-expand") ? next : null;
      if (collapsed && !button) {
        const expand = document.createElement("button");
        expand.type = "button";
        expand.className = "multimedia-summary-expand sr-only sr-only-focusable";
        expand.textContent = "Expand summary";
        summary.after(expand);
      } else if (!collapsed && button) {
        button.remove();
      }
    }

    if (multimediaSummaries.length) {
      multimediaSummaries.forEach(syncMultimediaSummary);
      const summaryObserver = new MutationObserver(function (mutations) {
        mutations.forEach(function (m) { syncMultimediaSummary(m.target); });
      });
      multimediaSummaries.forEach(function (summary) {
        summaryObserver.observe(summary, { attributes: true, attributeFilter: ["class"] });
      });
      $(document).on("click", ".multimedia-summary-expand", function () {
        const summary = this.previousElementSibling;
        $(summary).trigger("click");
        summary.setAttribute("tabindex", "-1");
        summary.focus();
      });
    }

    console.log("Collapsible functionality ready");
  });

  // Initialize enhanced navigation highlighting
  document.addEventListener("DOMContentLoaded", function () {
    console.log("Initializing enhanced navigation highlighting...");
    if (typeof enhancedNavigationHighlighting === "function") {
      enhancedNavigationHighlighting();
    } else {
      console.warn("enhancedNavigationHighlighting function not found");
    }
  });

  // A home-page table that is wider than its column scrolls sideways, and a
  // phone shows no scrollbar until it is touched. Each such table gets a class
  // for each side beyond which more of it lies, and the stylesheet draws a
  // shadow on that side (table-scroll-cue in custom.scss). A ResizeObserver on
  // the table and its rows catches every change of width, including those of
  // the text-size control, which leave the window's size alone.
  document.addEventListener("DOMContentLoaded", function () {
    const tables = document.querySelectorAll(".home-section table");
    if (!tables.length) {
      return;
    }
    function markScrollCues(table) {
      const hidden = table.scrollWidth - table.clientWidth;
      table.classList.toggle("scroll-cue-left", hidden > 1 && table.scrollLeft > 1);
      table.classList.toggle("scroll-cue-right", hidden > 1 && table.scrollLeft < hidden - 1);
    }
    const observer = "ResizeObserver" in window
      ? new ResizeObserver(function (entries) {
          entries.forEach(function (entry) {
            const table = entry.target.closest("table");
            if (table) {
              markScrollCues(table);
            }
          });
        })
      : null;
    tables.forEach(function (table) {
      markScrollCues(table);
      table.addEventListener("scroll", function () { markScrollCues(table); }, { passive: true });
      if (observer) {
        observer.observe(table);
        Array.prototype.forEach.call(table.children, function (part) { observer.observe(part); });
      }
    });
    if (!observer) {
      window.addEventListener("resize", function () { tables.forEach(markScrollCues); });
    }
  });
})(jQuery);
