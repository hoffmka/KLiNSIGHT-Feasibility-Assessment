# ==============================================================================
# KLiNSIGHT – Diagnostics: run the SQL scripts and export the results as CSV
# ==============================================================================
# Runs diagnostics/metadata.sql and diagnostics/general_concepts.sql on the local
# OMOP CDM and writes every query result to a CSV file, together with a log file,
# to output/diagnostics/<SITE_ID>_results.
# Run from the Study Package folder (as codeToRun.R); the configuration is read
# from .env (see diagnostics/README.md). KLiNSIGHT only. PostgreSQL only.
# Only temporary tables are created; the database is not modified.

# setwd("~/Documents/klinsight-feasibility-assessment")

# Packages are provided by renv (renv::restore()).

library(DatabaseConnector)
library(dotenv)

# ---- Configuration (from .env) -------------------------------------------------

load_dot_env()

site          <- Sys.getenv("SITE_ID", Sys.getenv("SITE", "SITE"))
cdmSchema     <- Sys.getenv("CDM_SCHEMA")
vocabSchema   <- Sys.getenv("VOCAB_SCHEMA", cdmSchema)
resultsSchema <- Sys.getenv("RESULTS_SCHEMA", Sys.getenv("COHORT_SCHEMA"))   # Achilles results

connectionDetails <- createConnectionDetails(
  dbms         = Sys.getenv("DB_DBMS"),
  server       = Sys.getenv("DB_SERVER"),
  port         = Sys.getenv("DB_PORT"),
  user         = Sys.getenv("DB_USER"),
  password     = Sys.getenv("DB_PASSWORD"),
  pathToDriver = Sys.getenv("DB_PATHTODRIVER", "jdbcDrivers")
)

sqlFiles <- file.path("diagnostics", c("metadata.sql", "general_concepts.sql"))
csvSep   <- ";"

# ---- No changes needed below this line ---------------------------------------

if (Sys.getenv("DB_DBMS") != "postgresql")
  stop("The diagnostics SQL scripts require PostgreSQL (DB_DBMS=postgresql).")

outputDir <- file.path("output", "diagnostics", paste0(site, "_results"))
dir.create(outputDir, recursive = TRUE, showWarnings = FALSE)
logFile <- file.path(outputDir, paste0(site, "_log.txt"))

logMsg <- function(...) {
  line <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "  ", paste0(...))
  message(line)
  cat(line, "\n", file = logFile, append = TRUE, sep = "")
}

# Split a SQL script into statements. Comments are removed, ';' inside quotes is
# kept, and a comment line "-- csv: name" sets the CSV name for the next query.
splitSqlScript <- function(text) {
  chars <- strsplit(text, "")[[1]]
  n <- length(chars)
  statements <- character(0); csvNames <- character(0)
  current <- character(0); pendingName <- NA_character_
  i <- 1
  while (i <= n) {
    ch <- chars[i]; nx <- if (i < n) chars[i + 1] else ""
    if (ch == "-" && nx == "-") {
      j <- i
      while (j <= n && chars[j] != "\n") j <- j + 1
      comment <- paste(chars[i:(j - 1)], collapse = "")
      m <- regmatches(comment, regexec("^--\\s*csv:\\s*([A-Za-z0-9_.-]+)", comment))[[1]]
      if (length(m) == 2) pendingName <- m[2]
      current <- c(current, " "); i <- j
    } else if (ch == "/" && nx == "*") {
      j <- i + 2
      while (j < n && !(chars[j] == "*" && chars[j + 1] == "/")) j <- j + 1
      current <- c(current, " "); i <- j + 2
    } else if (ch == "'") {
      j <- i + 1
      repeat {
        if (j > n) break
        if (chars[j] == "'") { if (j < n && chars[j + 1] == "'") { j <- j + 2; next }; break }
        j <- j + 1
      }
      current <- c(current, chars[i:min(j, n)]); i <- j + 1
    } else if (ch == ";") {
      stmt <- trimws(paste(current, collapse = ""))
      if (nchar(stmt) > 0) { statements <- c(statements, stmt); csvNames <- c(csvNames, pendingName) }
      current <- character(0); pendingName <- NA_character_; i <- i + 1
    } else {
      current <- c(current, ch); i <- i + 1
    }
  }
  stmt <- trimws(paste(current, collapse = ""))
  if (nchar(stmt) > 0) { statements <- c(statements, stmt); csvNames <- c(csvNames, pendingName) }
  data.frame(sql = statements, csv = csvNames, stringsAsFactors = FALSE)
}

searchPath <- paste(unique(c(resultsSchema, vocabSchema, cdmSchema, "public")), collapse = ", ")
logMsg("KLiNSIGHT data readiness, site ", site)
logMsg(R.version.string, ", DatabaseConnector ", as.character(packageVersion("DatabaseConnector")))
logMsg("search_path: ", searchPath)

con <- DatabaseConnector::connect(connectionDetails)
errors <- 0

tryCatch({
  for (sqlFile in sqlFiles) {
    if (!file.exists(sqlFile)) {
      logMsg("ERROR: file not found: ", sqlFile); errors <- errors + 1; next
    }
    logMsg("Running ", sqlFile)
    statements <- splitSqlScript(gsub("\r\n", "\n", readr::read_file(sqlFile), fixed = TRUE))
    # The search_path is set here; settings inside the SQL file are ignored.
    statements <- statements[!grepl("^set\\s+search_path", statements$sql, ignore.case = TRUE), ]
    DBI::dbExecute(con, paste("set search_path to", searchPath))

    for (k in seq_len(nrow(statements))) {
      sql <- statements$sql[k]
      name <- statements$csv[k]
      start <- Sys.time()
      result <- tryCatch({
        if (grepl("^(select|with)\\b", sql, ignore.case = TRUE)) {
          res <- DBI::dbGetQuery(con, sql)
          names(res) <- tolower(names(res))
          if (is.na(name)) name <- paste0(tools::file_path_sans_ext(sqlFile), "_query", k)
          f <- file.path(outputDir, paste0(site, "_", name, ".csv"))
          write.table(res, f, sep = csvSep, row.names = FALSE, na = "",
                      qmethod = "double", fileEncoding = "UTF-8")
          sprintf("%s written (%d rows)", basename(f), nrow(res))
        } else {
          DBI::dbExecute(con, sql)
          NULL
        }
      }, error = function(e) {
        errors <<- errors + 1
        paste0("ERROR in ", ifelse(is.na(name), substr(sql, 1, 60), name), ": ", conditionMessage(e))
      })
      if (!is.null(result))
        logMsg(result, sprintf("  [%.1f s]", as.numeric(difftime(Sys.time(), start, units = "secs"))))
    }
  }
}, finally = {
  DBI::dbDisconnect(con)
})

logMsg("Finished with ", errors, " error(s).")
message("Please upload the folder ", normalizePath(outputDir), " (e.g. as ZIP) to your KLiNSIGHT upload share.")
