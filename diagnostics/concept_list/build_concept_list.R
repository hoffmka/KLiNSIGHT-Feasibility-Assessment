# ==============================================================================
# KLiNSIGHT – Build the concept list (study team only, not for data partners)
# ==============================================================================
# Runs diagnostics/concept_list/concepts_generator.sql against an OMOP vocabulary
# and writes to output/diagnostics/concept_list/:
#   - concepts_insert.sql   the insert statement with all concept IDs
#   - generator_*.csv       checks (codes without match, distribution, cross-check)
# With updateGeneralConcepts = TRUE the list is also written into
# diagnostics/general_concepts.sql (replaces the existing insert block).
# Run from the Study Package folder; the configuration is read from .env.
# Use a vocabulary that contains all relevant vocabularies (international list).
# PostgreSQL only. Only temporary tables are created.

# setwd("~/Documents/klinsight-feasibility-assessment")

library(DatabaseConnector)
library(dotenv)

# ---- Configuration -------------------------------------------------------------

load_dot_env()

vocabSchema <- Sys.getenv("VOCAB_SCHEMA", Sys.getenv("CDM_SCHEMA"))

connectionDetails <- createConnectionDetails(
  dbms         = Sys.getenv("DB_DBMS"),
  server       = Sys.getenv("DB_SERVER"),
  port         = Sys.getenv("DB_PORT"),
  user         = Sys.getenv("DB_USER"),
  password     = Sys.getenv("DB_PASSWORD"),
  pathToDriver = Sys.getenv("DB_PATHTODRIVER", "jdbcDrivers")
)

generatorFile         <- file.path("diagnostics", "concept_list", "concepts_generator.sql")
generalConceptsFile   <- file.path("diagnostics", "general_concepts.sql")
updateGeneralConcepts <- FALSE   # TRUE: write the new list into general_concepts.sql
csvSep                <- ";"

# ---- No changes needed below this line ---------------------------------------

if (Sys.getenv("DB_DBMS") != "postgresql")
  stop("The generator requires PostgreSQL (DB_DBMS=postgresql).")
if (vocabSchema == "")
  stop("Set VOCAB_SCHEMA or CDM_SCHEMA in .env.")

outputDir <- file.path("output", "diagnostics", "concept_list")
dir.create(outputDir, recursive = TRUE, showWarnings = FALSE)
insertFile <- file.path(outputDir, "concepts_insert.sql")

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

# Replace the block "insert into concepts(concept_id) values ... ;" in a SQL file.
replaceConceptList <- function(file, insertSql) {
  lines <- readLines(file, encoding = "UTF-8", warn = FALSE)
  from <- grep("^\\s*insert\\s+into\\s+concepts\\s*\\(concept_id\\)\\s+values", lines, ignore.case = TRUE)
  if (length(from) != 1) stop("Expected exactly one concept insert block in ", file)
  to <- from - 1 + which(trimws(lines[from:length(lines)]) == ";")[1]
  if (is.na(to)) stop("End of the concept insert block (line ';') not found in ", file)
  newLines <- c(lines[seq_len(from - 1)], strsplit(insertSql, "\n")[[1]],
                if (to < length(lines)) lines[(to + 1):length(lines)])
  writeLines(newLines, file, useBytes = TRUE)
  invisible(to - from - 1)
}

statements <- splitSqlScript(gsub("\r\n", "\n", readr::read_file(generatorFile), fixed = TRUE))
statements <- statements[!grepl("^set\\s+search_path", statements$sql, ignore.case = TRUE), ]

con <- DatabaseConnector::connect(connectionDetails)
tryCatch({
  DBI::dbExecute(con, paste("set search_path to", vocabSchema, ", public"))
  vocabVersion <- tryCatch(
    DBI::dbGetQuery(con, "select vocabulary_version from vocabulary where vocabulary_id = 'None'")[1, 1],
    error = function(e) NA)
  message("Vocabulary schema: ", vocabSchema, ", version: ", vocabVersion)

  for (k in seq_len(nrow(statements))) {
    sql <- statements$sql[k]
    if (grepl("^(select|with)\\b", sql, ignore.case = TRUE)) {
      res <- DBI::dbGetQuery(con, sql)
      names(res) <- tolower(names(res))
      if ("insert_anweisung" %in% names(res)) {
        insertSql <- res$insert_anweisung[1]
        writeLines(insertSql, insertFile, useBytes = TRUE)
        message(insertFile, " written (", sum(grepl("^\\(", strsplit(insertSql, "\n")[[1]])), " concepts).")
      } else {
        name <- statements$csv[k]
        if (is.na(name)) name <- paste0("generator_query", k)
        f <- file.path(outputDir, paste0(name, ".csv"))
        write.table(res, f, sep = csvSep, row.names = FALSE, na = "",
                    qmethod = "double", fileEncoding = "UTF-8")
        message(f, " written (", nrow(res), " rows).")
      }
    } else {
      DBI::dbExecute(con, sql)
    }
  }
}, finally = {
  DBI::dbDisconnect(con)
})

if (updateGeneralConcepts) {
  old <- replaceConceptList(generalConceptsFile, readr::read_file(insertFile))
  message(generalConceptsFile, " updated (previously ", old, " concepts). ",
          "Review the diff before committing; the header comment may need the new vocabulary version.")
} else {
  message("general_concepts.sql was not changed (updateGeneralConcepts = FALSE).")
}
