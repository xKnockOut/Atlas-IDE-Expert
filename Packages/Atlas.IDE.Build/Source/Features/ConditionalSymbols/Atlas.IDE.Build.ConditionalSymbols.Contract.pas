/// <summary>Vertrag der bedingten Symbole: Bericht des Servers, Zeilen des Fensters, Sprungziele und Dienste der
/// IDE.</summary>
/// <remarks>
/// Bedingte Symbole (#572): Vertrag zwischen dem Kern (Atlas.IDE.Build.ConditionalSymbols.View: Antwort lesen) und der
/// IDE-Seite (Hosting); dazu die Zeilen des Fensters (je Symbol eine) und das Ziel des Sprungs. Den Bericht liefert der
/// Server (atlas.server.conditionalSymbols): je Symbol des Projekts der Befund (in Ordnung, unbekannt, ungenutzt), die
/// Zahl und die Stellen der Abfragen und woher das Symbol kommt; das Plugin liest weder die Projektdatei noch die
/// Quelltexte.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Befund zu einem Symbol (wie im Bericht des Servers): Unknown = mindestens eine Abfrage hat in ihrer
  /// Datei immer dasselbe Ergebnis, Unused = gesetzt, aber nie abgefragt.</summary>
  TAtlasConditionalStatus = (Ok, Unknown, Unused);
  {$SCOPEDENUMS OFF}

  /// <summary>Stelle in einer Datei des Projekts; Zeile und Spalte zählen ab 1.</summary>
  TAtlasConditionalPlace = record
    FileName: string;
    Line: Integer;
    Column: Integer;
  end;

  TAtlasConditionalSymbol = record
    /// <summary>Großschreibung.</summary>
    Name: string;
    Status: TAtlasConditionalStatus;
    /// <summary>Zahl aller Abfragen; QueryPlaces nennt nur die ersten.</summary>
    Queries: Integer;
    /// <summary>Davon die, deren Ergebnis in ihrer Datei immer dasselbe ist.</summary>
    UnknownQueries: Integer;
    /// <summary>Zahl der {$DEFINE} in den Dateien des Projekts.</summary>
    Definitions: Integer;
    /// <summary>Setzt der Compiler das Symbol selbst?</summary>
    Compiler: Boolean;
    /// <summary>Steht es in conditionals.external?</summary>
    External: Boolean;
    /// <summary>Konfigurationen und Plattformen der Projektoptionen, in denen das Symbol gesetzt ist.</summary>
    ProjectColumns: TArray<string>;
    QueryPlaces: TArray<TAtlasConditionalPlace>;
    DefinitionPlaces: TArray<TAtlasConditionalPlace>;
  end;

  TAtlasConditionalReport = record
    Project: string;
    /// <summary>Alle Konfigurationen und Plattformen der Projektoptionen.</summary>
    Columns: TArray<string>;
    /// <summary>Wie viele Dateien gelesen wurden (ohne Include-Dateien).</summary>
    Files: Integer;
    /// <summary>Wie viele Symbole einen Befund haben.</summary>
    IssueCount: Integer;
    /// <summary>Eine Include-Datei war nicht lesbar: Der Bericht ist unsicher.</summary>
    Uncertain: Boolean;
    Symbols: TArray<TAtlasConditionalSymbol>;
  end;

  TAtlasConditionalRows = record
  public
    /// <summary>Indizes der Symbole, die das Fenster zeigt: die mit Befund, mit AShowAll alle.</summary>
    class function Build(const AReport: TAtlasConditionalReport; AShowAll: Boolean): TArray<Integer>; static;
    /// <summary>Wohin ein Doppelklick springt: die erste Abfrage, sonst die erste Definition. False, wenn der Bericht
    /// keine Stelle nennt (etwa ein Symbol nur aus den Projektoptionen).</summary>
    class function JumpTarget(const ASymbol: TAtlasConditionalSymbol; out APlace: TAtlasConditionalPlace): Boolean;
      static;
    /// <summary>Sind die Projektoptionen in allen Konfigurationen und Plattformen gesetzt?</summary>
    class function InAllColumns(const AReport: TAtlasConditionalReport;
      const ASymbol: TAtlasConditionalSymbol): Boolean; static;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasConditionalRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdatei des Berichts (das aktive Projekt); '' ohne Projekt.</summary>
  TAtlasConditionalProject = reference to function: string;

  /// <summary>Antwort von atlas.server.conditionalSymbols lesen; False bei leerer oder unlesbarer Antwort.</summary>
  TAtlasConditionalRead = reference to function(const AText: string; out AReport: TAtlasConditionalReport): Boolean;

  /// <summary>Argumente des Befehls als JSON-Array für das Projekt (immer mit allen Symbolen; das Fenster filtert).
  /// </summary>
  TAtlasConditionalArguments = reference to function(const AProject: string): string;

  /// <summary>Datei öffnen und den Cursor auf die Stelle setzen.</summary>
  TAtlasConditionalOpen = reference to procedure(const APlace: TAtlasConditionalPlace);

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  TAtlasConditionalLogic = record
    Read: TAtlasConditionalRead;
    Arguments: TAtlasConditionalArguments;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasConditionalServices = record
    Logic: TAtlasConditionalLogic;
    Run: TAtlasConditionalRun;
    Project: TAtlasConditionalProject;
    Open: TAtlasConditionalOpen;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasConditionalRows }

class function TAtlasConditionalRows.Build(const AReport: TAtlasConditionalReport; AShowAll: Boolean):
  TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AReport.Symbols) do
  begin
    if AShowAll or (AReport.Symbols[mIndex].Status <> TAtlasConditionalStatus.Ok) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasConditionalRows.JumpTarget(const ASymbol: TAtlasConditionalSymbol;
  out APlace: TAtlasConditionalPlace): Boolean;
begin
  APlace := Default(TAtlasConditionalPlace);
  Result := True;
  if Length(ASymbol.QueryPlaces) > 0 then
  begin
    APlace := ASymbol.QueryPlaces[0];
  end
  else if Length(ASymbol.DefinitionPlaces) > 0 then
  begin
    APlace := ASymbol.DefinitionPlaces[0];
  end
  else
  begin
    Result := False;
  end;
end;

class function TAtlasConditionalRows.InAllColumns(const AReport: TAtlasConditionalReport;
  const ASymbol: TAtlasConditionalSymbol): Boolean;
begin
  Result := (Length(ASymbol.ProjectColumns) > 0) and (Length(ASymbol.ProjectColumns) >= Length(AReport.Columns));
end;

end.
