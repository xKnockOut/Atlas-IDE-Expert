/// <summary>Auslöser für Schnellbefehle und ///-Gerüste, Teil ohne Open Tools API.</summary>
/// <remarks>
/// Auslöser für Schnellbefehle (#293, #399) und ///-Gerüste (#88), Teil ohne
/// Open Tools API. Der Code Insight-Manager der IDE kennt kein
/// onTypeFormatting; Atlas erkennt die Lage nach jeder Änderung im Editor:
/// - Befehl: Die Zeile über dem Cursor beginnt mit „/Wort“ (nicht „//“) und
///   vor dem Cursor steht nur Leerraum, also wurde gerade Enter gedrückt.
///   Der Server bekommt ch = #10 an der Cursorposition.
/// - Gerüst: Vor dem Cursor steht nur Leerraum und „///“. Der Server bekommt
///   ch = '/'.
/// Ob der Server etwas daraus macht, entscheidet er (Befehl unbekannt,
/// abgeschaltet, keine Deklaration darunter). Damit Atlas nicht bei jedem
/// weiteren Zeichen erneut fragt, merkt sich die IDE-Schicht den Schlüssel
/// des letzten Auslösers.
/// Die Anfrage läuft im Hintergrund (sonst Hänger beim Tippen);
/// die Antwort gilt nur, solange Datei und Text unverändert sind (StillValid),
/// denn die Änderungen des Servers zählen auf diesen Stand. Hat sich der Text
/// inzwischen geändert (Einrückung nach Enter, weitergetippt), fragt die
/// IDE-Schicht mit dem neuen Stand erneut (RetryAfterStale, höchstens
/// cMaxRetries-mal hintereinander), statt den Befehl still fallen zu lassen.
/// Jeder Befehl hinterlässt eine Zeile im Protokoll (TimingText): Zeit von der
/// Änderung bis zur Antwort, davon beim Server, Versuch und Ausgang. Damit zeigt
/// ein Protokoll, ob ein langsamer Befehl am Server, an Wiederholungen oder am
/// Hauptthread der IDE hing.
/// Das eingesetzte Gerüst füllt der Platzhalter-Modus (#51): je Beschreibung
/// (zwischen "&gt;" und "&lt;/") ein leerer Platzhalter, Tab springt weiter, am Ende
/// steht der Cursor hinter dem letzten Tag.</remarks>
unit Atlas.IDE.Editor.Typing.SlashTrigger;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets;

type
{$SCOPEDENUMS ON}
  TAtlasSlashKind = (None, Command, DocComment);
{$SCOPEDENUMS OFF}

  TAtlasSlashTrigger = class
  public const
    /// <summary>Höchstens so oft hintereinander neu fragen, wenn die Antwort wegen eines geänderten Texts verfällt.
    /// </summary>
    cMaxRetries = 3;
  public
    /// <summary>APrevious: Zeile über dem Cursor; ABefore: Cursorzeile bis zum Cursor.</summary>
    class function Detect(const APrevious, ABefore: string): TAtlasSlashKind; static;
    /// <summary>Zeichen für onTypeFormatting: #10 bzw. '/'.</summary>
    class function TriggerChar(AKind: TAtlasSlashKind): string; static;
    /// <summary>Schlüssel gegen wiederholtes Auslösen an derselben Stelle.</summary>
    class function Key(const AFileName: string; ALine: Integer; AKind: TAtlasSlashKind;
      const APrevious: string): string; static;
    /// <summary>Gilt die Antwort für AAskedFile mit Text AAskedText noch für den Stand ANowFile, ANowText?</summary>
    class function StillValid(const AAskedFile, AAskedText, ANowFile, ANowText: string): Boolean; static;
    /// <summary>Verfallene Antwort (StillValid False): erneut fragen? Nur in derselben Datei und nach weniger als
    /// cMaxRetries Wiederholungen ARetries.</summary>
    class function RetryAfterStale(const AAskedFile, ANowFile: string; ARetries: Integer): Boolean; static;
    /// <summary>Protokollzeile zu einem Schnellbefehl: ATotalMs von der Änderung im Editor bis zur Antwort,
    /// davon AServerMs für die Anfrage, ARetry Wiederholungen davor (0 = erster Versuch), AOutcome der Ausgang.
    /// </summary>
    class function TimingText(ATotalMs, AServerMs: Int64; ARetry: Integer; const AOutcome: string): string; static;
    /// <summary>Platzhalter für ein eingesetztes ///-Gerüst AText: je leerer Beschreibung zwischen "&gt;" und
    /// "&lt;/" einer, die Endposition hinter dem letzten Tag (ohne abschließenden Zeilenumbruch). Ohne
    /// Beschreibung keine Platzhalter.</summary>
    class function DocCommentExpansion(const AText: string): TAtlasSnippetExpansion; static;
  end;

implementation

function IsLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z']);
end;

{ TAtlasSlashTrigger }

class function TAtlasSlashTrigger.Detect(const APrevious, ABefore: string): TAtlasSlashKind;
var
  mPrevious: string;
begin
  Result := TAtlasSlashKind.None;
  if TrimLeft(ABefore) = '///' then
  begin
    Exit(TAtlasSlashKind.DocComment);
  end;
  if Trim(ABefore) <> '' then
  begin
    Exit;
  end;
  mPrevious := TrimLeft(APrevious);
  if (Length(mPrevious) >= 2) and (mPrevious[1] = '/') and IsLetter(mPrevious[2]) then
  begin
    Result := TAtlasSlashKind.Command;
  end;
end;

class function TAtlasSlashTrigger.TriggerChar(AKind: TAtlasSlashKind): string;
begin
  Result := '/';
  if AKind = TAtlasSlashKind.Command then
  begin
    Result := #10;
  end;
end;

class function TAtlasSlashTrigger.Key(const AFileName: string; ALine: Integer; AKind: TAtlasSlashKind;
  const APrevious: string): string;
begin
  Result := Format('%s|%d|%d|%s', [AnsiUpperCase(AFileName), ALine, Ord(AKind), Trim(APrevious)]);
end;

class function TAtlasSlashTrigger.StillValid(const AAskedFile, AAskedText, ANowFile, ANowText: string): Boolean;
begin
  Result := SameText(AAskedFile, ANowFile) and (AAskedText = ANowText);
end;

class function TAtlasSlashTrigger.RetryAfterStale(const AAskedFile, ANowFile: string; ARetries: Integer): Boolean;
begin
  Result := SameText(AAskedFile, ANowFile) and (ARetries < cMaxRetries);
end;

const
  // Protokollzeile eines Schnellbefehls (TimingText).
  cTimingFormat = 'Schnellbefehl: %d ms bis zur Antwort, davon Server %d ms, Versuch %d: %s'; // german-ok Protokoll

class function TAtlasSlashTrigger.TimingText(ATotalMs, AServerMs: Int64; ARetry: Integer;
  const AOutcome: string): string;
begin
  Result := Format(cTimingFormat, [ATotalMs, AServerMs, ARetry + 1, AOutcome]);
end;

class function TAtlasSlashTrigger.DocCommentExpansion(const AText: string): TAtlasSnippetExpansion;
const
  // Ende einer leeren Beschreibung: ">" und der Anfang des schließenden Tags.
  cDescriptionEnd = '></';
var
  mIndex, mNumber, mStop: Integer;
  mField: TAtlasSnippetStop;
begin
  Result := Default(TAtlasSnippetExpansion);
  Result.Text := AText;
  mNumber := 0;
  mIndex := Pos(cDescriptionEnd, AText);
  while mIndex > 0 do
  begin
    Inc(mNumber);
    mField.Number := mNumber;
    // 0-basiert: das "<" hinter dem ">".
    mField.Start := mIndex;
    mField.Length := 0;
    Result.Stops := Result.Stops + [mField];
    mIndex := Pos(cDescriptionEnd, AText, mIndex + Length(cDescriptionEnd));
  end;
  if mNumber = 0 then
  begin
    Exit;
  end;
  mStop := Length(AText);
  while (mStop > 0) and CharInSet(AText[mStop], [#13, #10]) do
  begin
    Dec(mStop);
  end;
  mField.Number := 0;
  mField.Start := mStop;
  mField.Length := 0;
  Result.Stops := Result.Stops + [mField];
end;

end.
