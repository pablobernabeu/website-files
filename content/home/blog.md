+++
# A Recent Blog Posts section created with the Pages widget.
# This section displays recent blog posts from `content/post/`.

widget = "pages"  # See https://sourcethemes.com/academic/docs/page-builder/
headless = true  # This file represents a page section.
active = true  # Activate this widget? true/false
weight = 160  # Order that this section will appear.

title = "Blog and Resources"
subtitle = "Short essays, tutorials, inquiries and functions for running experiments, analysing data and other purposes.<br><span style='font-size:80%;'>Some of the [posts involving <i class='fa-brands fa-r-project' role='img' aria-label='R'></i>&nbsp;code](/categories/r/) were republished on [R-bloggers](https://www.r-bloggers.com), [R Weekly](https://rweekly.org/), [Data Science Central](https://www.datasciencecentral.com/) and [dev.to](https://dev.to/).</span>"

[content]
  # Page type to display. E.g. post, talk, or publication.
  page_type = "post"
  
  # Choose how many pages you would like to display (0 = all pages). The rest are
  # listed at /post/, which the link under the list names with the total.
  count = 20

  # Where that link leads. Without it, the link would follow the tag filter below
  # to /tags/s/, the page of the hidden 's' tag.
  archive = "post"
  
  # Choose how many pages you would like to offset by
  offset = 0

  # Page order. Descending (desc) or ascending (asc) date.
  order = "desc"

  # Filter posts by a taxonomy term.
  [content.filters]
    tag = "s"  # s = show
    category = ""
    publication_type = ""
    exclude_featured = false
  
[design]
  # Choose how many columns the section has. Valid values: 1 or 2.
  columns = 1
 
  # Toggle between the various page layout types.
  #   1 = List
  #   2 = Compact
  #   3 = Card
  #   4 = Citation (publication only)
  view = 2
  
[design.background]
  # Apply a background color, gradient, or image.
  #   Uncomment an option (by removing `#`) to apply it.
  #   Choose a light or dark text color by setting `text_color_light`.
  #   Any HTML color name or Hex value is valid.
  
  # Background color.
  # color = "navy"
  
  # Background gradient.
  # gradient_start = "DeepSkyBlue"
  # gradient_end = "SkyBlue"
  
  # Background image.
  # image = "background.jpg"  # Name of image in `static/img/`.
  # image_darken = 0.6  # Darken the image? Range 0-1 where 0 is transparent and 1 is opaque.

  # Text color (true=light or false=dark).
  # text_color_light = true  
  
[advanced]
 # Custom CSS. 
 css_style = ""
 
 # CSS class.
 css_class = ""
+++
