/**
 * FOYA Product Image Carousel — Pure JavaScript, No Dependencies
 * Supports: main image display, thumbnail navigation, prev/next buttons, keyboard nav
 */
(function() {
  'use strict';

  // Initialize all product galleries on the page
  function initGallery(galleryEl) {
    const mainImg = galleryEl.querySelector('.main-img img');
    const thumbList = galleryEl.querySelector('.thumb-list');
    if (!mainImg || !thumbList) return;

    const thumbs = thumbList.querySelectorAll('.thumb');
    if (thumbs.length <= 1) {
      // Hide nav buttons if only one image
      const nav = galleryEl.querySelector('.carousel-nav');
      if (nav) nav.style.display = 'none';
      return;
    }

    let currentIndex = 0;
    let images = [];

    // Collect all image sources from thumbs
    thumbs.forEach(function(thumb, idx) {
      const src = thumb.getAttribute('data-src') || thumb.getAttribute('src');
      if (src) images.push(src);
      thumb.addEventListener('click', function(e) {
        goToImage(idx);
      });
    });

    // Add prev/next navigation if not already present
    let prevBtn = galleryEl.querySelector('.carousel-btn-prev');
    let nextBtn = galleryEl.querySelector('.carousel-btn-next');
    if (!prevBtn || !nextBtn) {
      const nav = document.createElement('div');
      nav.className = 'carousel-nav';
      nav.innerHTML = '<button class="carousel-btn carousel-btn-prev" type="button" aria-label="Previous image">&#10094;</button>' +
                      '<button class="carousel-btn carousel-btn-next" type="button" aria-label="Next image">&#10095;</button>';
      galleryEl.querySelector('.main-img').appendChild(nav);
      prevBtn = nav.querySelector('.carousel-btn-prev');
      nextBtn = nav.querySelector('.carousel-btn-next');
    }

    prevBtn.addEventListener('click', function(e) {
      e.stopPropagation();
      goToImage(currentIndex - 1);
    });

    nextBtn.addEventListener('click', function(e) {
      e.stopPropagation();
      goToImage(currentIndex + 1);
    });

    function goToImage(index) {
      if (index < 0) index = images.length - 1;
      if (index >= images.length) index = 0;
      currentIndex = index;

      // Fade effect
      mainImg.style.opacity = '0.4';
      setTimeout(function() {
        mainImg.setAttribute('src', images[currentIndex]);
        mainImg.style.opacity = '1';
      }, 150);

      // Update active thumb
      thumbs.forEach(function(t) { t.classList.remove('active'); });
      if (thumbs[currentIndex]) thumbs[currentIndex].classList.add('active');

      // Scroll thumb into view
      if (thumbs[currentIndex]) {
        thumbs[currentIndex].scrollIntoView({ behavior: 'smooth', block: 'nearest', inline: 'center' });
      }
    }

    // Keyboard navigation
    galleryEl.addEventListener('keydown', function(e) {
      if (e.key === 'ArrowLeft') goToImage(currentIndex - 1);
      if (e.key === 'ArrowRight') goToImage(currentIndex + 1);
    });
    galleryEl.setAttribute('tabindex', '0');

    // Touch swipe support
    let touchStartX = 0;
    let touchEndX = 0;

    galleryEl.addEventListener('touchstart', function(e) {
      touchStartX = e.changedTouches[0].screenX;
    }, { passive: true });

    galleryEl.addEventListener('touchend', function(e) {
      touchEndX = e.changedTouches[0].screenX;
      handleSwipe();
    }, { passive: true });

    function handleSwipe() {
      const diff = touchStartX - touchEndX;
      if (Math.abs(diff) > 50) {
        if (diff > 0) goToImage(currentIndex + 1);
        else goToImage(currentIndex - 1);
      }
    }
  }

  // Auto-initialize all galleries when DOM is ready
  function ready(fn) {
    if (document.readyState !== 'loading') {
      fn();
    } else {
      document.addEventListener('DOMContentLoaded', fn);
    }
  }

  ready(function() {
    var galleries = document.querySelectorAll('.product-detail .gallery');
    galleries.forEach(function(g) { initGallery(g); });
  });
})();
