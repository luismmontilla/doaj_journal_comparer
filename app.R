library(shiny)
library(bslib)
library(dplyr)
library(readr)
library(DT)

# Columns we keep from the DOAJ export and the patterns used to find them.
doaj_columns <- list(
  Journal_Name             = "^Journal title$",
  ISSN_Print               = "^Journal ISSN \\(print version\\)$",
  ISSN_Online              = "^Journal EISSN \\(online version\\)$",
  Publisher = "^Publisher$",
  Country_Publisher        = "^Country of publisher$",
  Country_Organisation     = "^Country of other organisation$",
  Journal_License          = "^Journal license$",
  Open_Journals_Collective = "^Open Journals Collective$",
  Mirror_Journal           = "^Mirror Journal$",
  Subscribe_to_Open        = "^Subscribe to Open$"
)

multi_filter_columns <- c("Publisher", "Country_Publisher", "Country_Organisation", "Journal_License")
flag_filter_columns <- c("Open_Journals_Collective", "Mirror_Journal", "Subscribe_to_Open")
missing_label <- "(not specified)"

flag_choices <- c("All" = "all", "Yes" = "yes", "No" = "no")

display_names <- c(
  Journal_Name             = "Journal title",
  ISSN_Print               = "ISSN (print)",
  ISSN_Online              = "ISSN (online)",
  Publisher = "Publisher",
  Country_Publisher        = "Country of publisher",
  Country_Organisation     = "Country of organisation",
  Journal_License          = "Journal licence",
  Open_Journals_Collective = "Open Journals Collective",
  Mirror_Journal           = "Mirror journal",
  Subscribe_to_Open        = "Subscribe to open"
)

# The uploaded file must use the same column names as the DOAJ export so the
# comparison keys line up.
expected_user_columns <- c(
  Journal_Name = "Journal title",
  ISSN_1       = "Journal ISSN (print version)",
  ISSN_2       = "Journal EISSN (online version)"
)

verify_user_columns <- function(available) {
  matched <- lapply(expected_user_columns, function(expected) {
    hit <- which(tolower(trimws(available)) == tolower(expected))
    if (length(hit) > 0) available[hit[1]] else NA_character_
  })
  matched <- unlist(matched)

  list(
    matched = matched,
    missing = expected_user_columns[unname(is.na(matched))]
  )
}

normalise_flag <- function(x) {
  value <- trimws(x)
  yes <- tolower(value) %in% c("yes", "true", "y")
  no <- tolower(value) %in% c("no", "false", "n")
  case_when(
    is.na(value) ~ missing_label,
    yes ~ "Yes",
    no ~ "No",
    TRUE ~ value
  )
}

ui <- page_sidebar(
  title = "Journal Table Comparison",
  sidebar = sidebar(
    fileInput("user_file", "Upload CSV File (Table 2)",
              accept = c(".csv", "text/csv")),
    p("Table 2 must use the DOAJ column names: Journal title,",
      "Journal ISSN (print version), Journal EISSN (online version)."),
    textOutput("column_check"),
    hr(),
    h5("DOAJ pre-filters"),
    p("Filters apply to Table 1 and to the comparison. Leave a filter empty to include all values."),
    selectizeInput("publisher", "Publisher:",
                   choices = NULL, multiple = TRUE,
                   options = list(placeholder = "All publishers")),
    selectizeInput("country_publisher", "Country of publishing:",
                   choices = NULL, multiple = TRUE,
                   options = list(placeholder = "All countries")),
    selectizeInput("country_organisation", "Country of organisation:",
                   choices = NULL, multiple = TRUE,
                   options = list(placeholder = "All countries")),
    selectizeInput("journal_license", "Journal licence:",
                   choices = NULL, multiple = TRUE,
                   options = list(placeholder = "All licences")),
    selectInput("ojc_filter", "Open Journals Collective:",
                choices = flag_choices, selected = "all"),
    selectInput("mirror_filter", "Mirror journal:",
                choices = flag_choices, selected = "all"),
    selectInput("s2o_filter", "Subscribe to open:",
                choices = flag_choices, selected = "all"),
    actionButton("reset_filters", "Load all DOAJ rows",
                 class = "btn-outline-secondary btn-sm"),
    hr(),
    p("Table 1 is loaded from DOAJ.org"),
    p("Table 2 is your uploaded file"),
    hr(),
    p("Compare tables by journal name or ISSN")
  ),

  layout_columns(
    card(
      card_header("Table 1: DOAJ Journals"),
      card_body(
        textOutput("doaj_count"),
        DTOutput("table1")
      )
    ),
    card(
      card_header("Table 2: User Upload"),
      card_body(
        DTOutput("table2")
      )
    ),
    col_widths = c(6, 6)
  ),

  card(
    card_header("Comparison Results"),
    card_body(
      layout_columns(
        card(
          card_header("Table 3: Only in DOAJ"),
          card_body(
            downloadButton("download_only_t1", "Download CSV", class = "btn-sm"),
            DTOutput("only_table1")
          )
        ),
        card(
          card_header("Table 4: Only in User File"),
          card_body(
            downloadButton("download_only_t2", "Download CSV", class = "btn-sm"),
            DTOutput("only_table2")
          )
        ),
        card(
          card_header("Table 5: Common to Both Tables"),
          card_body(
            downloadButton("download_common", "Download CSV", class = "btn-sm"),
            DTOutput("common_table")
          )
        ),
        col_widths = c(4, 4, 4)
      )
    )
  )
)

server <- function(input, output, session) {

  # Download the DOAJ export once per session and keep only the columns we use.
  doaj_data_raw <- reactive({
    withProgress(message = "Loading DOAJ data...", value = 0, {
      tryCatch({
        raw <- read_csv("https://doaj.org/csv", show_col_types = FALSE)

        columns <- lapply(doaj_columns, function(pattern) {
          hit <- grep(pattern, names(raw), ignore.case = TRUE, value = TRUE)
          if (length(hit) > 0) as.character(raw[[hit[1]]]) else rep(NA_character_, nrow(raw))
        })
        data <- as_tibble(columns, .name_repair = "minimal")

        data |>
          mutate(across(all_of(c(multi_filter_columns, flag_filter_columns)),
                        ~ coalesce(as.character(.), missing_label))) |>
          mutate(across(all_of(flag_filter_columns), normalise_flag))
      }, error = function(e) {
        showNotification(paste("Error loading DOAJ data:", e$message), type = "error")
        as_tibble(lapply(doaj_columns, function(x) character(0)), .name_repair = "minimal")
      })
    })
  })

  # Values offered by the categorical filter inputs.
  filter_choices <- reactive({
    data <- doaj_data_raw()
    lapply(multi_filter_columns, function(column) sort(unique(data[[column]]))) |>
      setNames(multi_filter_columns)
  })

  observe({
    choices <- filter_choices()
    updateSelectizeInput(session, "publisher", choices = choices$Publisher)
    updateSelectizeInput(session, "country_publisher", choices = choices$Country_Publisher)
    updateSelectizeInput(session, "country_organisation", choices = choices$Country_Organisation)
    updateSelectizeInput(session, "journal_license", choices = choices$Journal_License)
  })

  # Apply all selected filters to the DOAJ data.
  doaj_data <- reactive({
    data <- doaj_data_raw()

    selected_multi <- list(
      Publisher    = input$publisher,
      Country_Publisher    = input$country_publisher,
      Country_Organisation = input$country_organisation,
      Journal_License      = input$journal_license
    )
    for (column in names(selected_multi)) {
      values <- selected_multi[[column]]
      if (length(values) > 0 && !all(is.na(values)) && !any(values == "")) {
        data <- data |> filter(.data[[column]] %in% values)
      }
    }

    selected_flags <- list(
      Open_Journals_Collective = input$ojc_filter,
      Mirror_Journal           = input$mirror_filter,
      Subscribe_to_Open        = input$s2o_filter
    )
    for (column in names(selected_flags)) {
      value <- selected_flags[[column]]
      if (!is.null(value) && value != "all") {
        data <- data |> filter(tolower(.data[[column]]) == value)
      }
    }

    data
  })

  observeEvent(input$reset_filters, {
    choices <- filter_choices()
    updateSelectizeInput(session, "publisher",
                         choices = choices$Publisher, selected = character(0))
    updateSelectizeInput(session, "country_publisher",
                         choices = choices$Country_Publisher, selected = character(0))
    updateSelectizeInput(session, "country_organisation",
                         choices = choices$Country_Organisation, selected = character(0))
    updateSelectizeInput(session, "journal_license",
                         choices = choices$Journal_License, selected = character(0))
    updateSelectInput(session, "ojc_filter", selected = "all")
    updateSelectInput(session, "mirror_filter", selected = "all")
    updateSelectInput(session, "s2o_filter", selected = "all")
  })

  # Read and verify the uploaded CSV
  user_file_data <- reactive({
    req(input$user_file)

    tryCatch({
      read_csv(input$user_file$datapath, show_col_types = FALSE)
    }, error = function(e) {
      showNotification(paste("Error loading user file:", e$message), type = "error")
      NULL
    })
  })

  user_validation <- reactive({
    data <- user_file_data()
    if (is.null(data)) {
      return(list(ok = FALSE,
                  message = "Could not read the uploaded file."))
    }

    check <- verify_user_columns(names(data))
    if (length(check$missing) > 0) {
      showNotification(
        paste("Table 2 is missing required column(s):",
              paste(check$missing, collapse = ", "),
              "- expected:", paste(unname(expected_user_columns), collapse = ", ")),
        type = "error", duration = 10
      )
      list(ok = FALSE,
           message = paste("Column check failed. Missing:",
                           paste(check$missing, collapse = ", "),
                           "| Found:", paste(names(data), collapse = ", ")))
    } else {
      list(ok = TRUE,
           matched = check$matched,
           message = paste("Table 2 columns verified:",
                           paste(unname(check$matched), collapse = ", ")))
    }
  })

  user_data <- reactive({
    check <- user_validation()
    if (!isTRUE(check$ok)) return(NULL)

    data <- user_file_data() |> select(all_of(unname(check$matched)))
    names(data) <- names(check$matched)
    data
  })

  output$column_check <- renderText({
    if (is.null(input$user_file)) return("Upload a CSV to check its columns.")
    user_validation()$message
  })

  # Display tables
  output$doaj_count <- renderText({
    total <- nrow(doaj_data_raw())
    shown <- nrow(doaj_data())
    sprintf("Showing %s of %s DOAJ journals after filters",
            format(shown, big.mark = ","), format(total, big.mark = ","))
  })

  output$table1 <- renderDT({
    data <- doaj_data() |> select(all_of(names(display_names)))
    names(data) <- unname(display_names[names(data)])

    datatable(
      data,
      rownames = FALSE,
      options = list(
        pageLength = 25,
        lengthMenu = list(c(10, 25, 50, 100), c(10, 25, 50, 100)),
        serverSide = TRUE,
        scrollX = TRUE,
        language = list(info = "Showing _START_ to _END_ of _TOTAL_ journals")
      )
    )
  })

  output$table2 <- renderDT({
    req(user_data())
    datatable(user_data(), options = list(pageLength = 5, scrollX = TRUE))
  })

  # Comparison logic
  comparison <- reactive({
    req(user_data())

    table1 <- doaj_data() |> select(Journal_Name, ISSN_Print, ISSN_Online)
    table2 <- user_data()

    # Create comparison keys (combining all ISSN columns)
    table1_keys <- table1 |>
      mutate(key = paste(Journal_Name, ISSN_Print, ISSN_Online, sep = "|")) |>
      pull(key)

    table2_keys <- table2 |>
      mutate(key = paste(Journal_Name, ISSN_1, ISSN_2, sep = "|")) |>
      pull(key)

    # Find unique and shared items
    only_t1_keys <- setdiff(table1_keys, table2_keys)
    only_t2_keys <- setdiff(table2_keys, table1_keys)
    common_keys <- intersect(table1_keys, table2_keys)

    list(
      only_table1 = table1 |>
        mutate(key = paste(Journal_Name, ISSN_Print, ISSN_Online, sep = "|")) |>
        filter(key %in% only_t1_keys) |>
        select(-key),
      only_table2 = table2 |>
        mutate(key = paste(Journal_Name, ISSN_1, ISSN_2, sep = "|")) |>
        filter(key %in% only_t2_keys) |>
        select(-key),
      common = table1 |>
        mutate(key = paste(Journal_Name, ISSN_Print, ISSN_Online, sep = "|")) |>
        filter(key %in% common_keys) |>
        select(-key)
    )
  })

  output$only_table1 <- renderDT({
    req(comparison())
    datatable(comparison()$only_table1, rownames = FALSE,
              options = list(pageLength = 25, serverSide = TRUE, scrollX = TRUE))
  })

  output$only_table2 <- renderDT({
    req(comparison())
    datatable(comparison()$only_table2, rownames = FALSE,
              options = list(pageLength = 25, serverSide = TRUE, scrollX = TRUE))
  })

  output$common_table <- renderDT({
    req(comparison())
    datatable(comparison()$common, rownames = FALSE,
              options = list(pageLength = 25, serverSide = TRUE, scrollX = TRUE))
  })

  # CSV downloads for the three comparison tables
  output$download_only_t1 <- downloadHandler(
    filename = function() "only_in_doaj.csv",
    content = function(file) {
      req(comparison())
      comparison()$only_table1 |> write_csv(file)
    }
  )

  output$download_only_t2 <- downloadHandler(
    filename = function() "only_in_user_file.csv",
    content = function(file) {
      req(comparison())
      comparison()$only_table2 |> write_csv(file)
    }
  )

  output$download_common <- downloadHandler(
    filename = function() "common_journals.csv",
    content = function(file) {
      req(comparison())
      comparison()$common |> write_csv(file)
    }
  )
}

shinyApp(ui = ui, server = server)
