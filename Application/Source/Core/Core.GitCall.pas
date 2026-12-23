/// <summary>Gemeinsamer Zugang der Serverteile zu git: feste Optionen, Zeitlimit, Abbruch und ein Ergebnis mit
/// Exit-Code und Fehlergrund.</summary>
/// <remarks>
/// Host-Rolle Core. Merge-Risiken, check_ci, Suche nach dem Verursacher, temporäre Arbeitskopien, erzeugte Dateien,
/// --changed, Hotspots, Symbolhistorie, Suche im Verlauf, Korpus und Stückliste rufen git hierüber auf. Den
/// Prozessläufer reicht die Shell herein (TCoreVcsAccess.Runner); Core startet selbst keinen Prozess.
///
/// Jeder Aufruf läuft mit denselben Optionen wie im Git-Anbieter der Versionsverwaltung
/// (Atlas.VersionControl.Repository.Providers.Git), gleich was der Benutzer eingestellt hat:
///   --no-optional-locks                 schreibt den Index nicht nebenbei zurück und stört so kein gleichzeitiges git
///   -c core.quotepath=off               Pfade mit Umlauten als UTF-8 statt Oktalfolgen; Namen mit Steuerzeichen und
///                                       Anführungszeichen setzt git weiterhin in Anführungszeichen
///                                       (TChangedFiles.UnquotePath)
///   -c color.ui=false                   keine Farbcodes
///   -c log.showSignature=false          log und show ohne die Zeilen von gpg
///   -c i18n.logOutputEncoding=UTF-8     Nachrichten in UTF-8
/// Wer den Text eines Unterschieds liest, nimmt Patch: Es ergänzt TSymbolCommits.PatchOptions, ohne die diff.external
/// oder diff.noprefix des Benutzers die Ausgabe unlesbar machen.
///
/// Welcher Exit-Code Erfolg heißt, entscheidet der Aufrufer am Ergebnis: Ok nimmt nur 0, EndedWith die genannten. So
/// sieht man der Stelle an, dass „merge-tree“ mit 1 einen Konflikt und „grep“ mit 1 „kein Treffer“ meldet, während
/// „check-ignore“ mit 1 „nicht ignoriert“ sagt.</remarks>
unit Core.GitCall;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Ende eines Aufrufs von git oder eines anderen Programms.</summary>
  TToolResult = record
  public const
    /// <summary>ExitCode eines Prozesses, der nicht von selbst endete oder nicht startete.</summary>
    cNoExitCode = -1;
  public
    /// <summary>Wie der Lauf endete; Ok, sobald der Prozess von selbst endete, auch mit einem Exit-Code ungleich
    /// 0.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Exit-Code; cNoExitCode, wenn Outcome nicht Ok ist.</summary>
    ExitCode: Integer;
    /// <summary>stdout als Text ohne BOM; Zeilen, die kein UTF-8 sind (Quelltext in Windows-1252), als
    /// Windows-1252.</summary>
    Text: string;
    /// <summary>stderr; nennt Pfade und gehört nie ins Protokoll.</summary>
    ErrorText: string;
    /// <summary>Warum der Aufruf nicht mit Exit-Code 0 endete, in der aktuellen Sprache: Exit-Code, fehlendes oder nicht
    /// startendes Programm, Zeitlimit, Abbruch oder zu viel Ausgabe, dahinter stderr. Der allein genügt nicht: Er
    /// fehlt, wenn der Prozess vorher endet (Speichermangel), oder ist nur die letzte Fortschrittsmeldung.</summary>
    Reason: string;
    /// <summary>Der Prozessläufer hat den Lauf beendet, weil die Ausgabe zu groß wurde.</summary>
    TooLarge: Boolean;
    /// <summary>Ergebnis des Laufs ARun von AExecutable mit dem Zeitlimit ATimeoutMs.</summary>
    class function From(const ARun: TAtlasVcsRunResult; const AExecutable: string; ATimeoutMs: Cardinal):
      TToolResult; static;
    /// <summary>Mit Exit-Code 0 beendet?</summary>
    function Ok: Boolean; overload;
    /// <summary>Mit Exit-Code 0 beendet? AText ist dann die Ausgabe, sonst der Grund.</summary>
    function Ok(out AText: string): Boolean; overload;
    /// <summary>Mit einem der Exit-Codes AExitCodes beendet? AText ist dann die Ausgabe, sonst der Grund.</summary>
    function EndedWith(const AExitCodes: array of Integer; out AText: string): Boolean;
    /// <summary>Zeilen der Ausgabe ohne Zeilenende; getrennt wird nur an LF, ein einzelnes CR gehört zur Zeile.
    /// </summary>
    function Lines: TArray<string>;
  end;

  /// <summary>git mit AArgs im Ordner AFolder.</summary>
  TGitCall = reference to function(const AFolder: string; const AArgs: TArray<string>): TToolResult;

  /// <summary>Aufrufe von git und anderen Programmen über den Prozessläufer der Versionsverwaltung.</summary>
  TGitCalls = class
  public const
    /// <summary>Exit-Code, mit dem git nach „fatal: …“ endet (kein Repository, Pfad oder Stand unbekannt).</summary>
    cFatal = 128;
  public
    /// <summary>Optionen vor jedem Befehl (Kopf der Unit).</summary>
    class function FixedOptions: TArray<string>; static;
    /// <summary>Startet das Programm AExecutable mit AArgs im Ordner AFolder, ohne feste Optionen.</summary>
    class function RunTool(const ARunner: IAtlasVcsRunner; const AExecutable, AFolder: string;
      const AArgs: TArray<string>; ATimeoutMs: Cardinal): TToolResult; static;
    /// <summary>Startet git (AGit) mit den festen Optionen und AArgs im Ordner AFolder.</summary>
    class function Run(const ARunner: IAtlasVcsRunner; const AGit, AFolder: string; const AArgs: TArray<string>;
      ATimeoutMs: Cardinal): TToolResult; static;
    /// <summary>Zugang zu git (AGit) über ARunner mit dem Zeitlimit ATimeoutMs je Aufruf. ACancelled wird vor jedem
    /// Aufruf gefragt, dann endet er mit Cancelled, ohne git zu starten; nil = nie. Einen laufenden Aufruf bricht nur
    /// der Prozessläufer ab.</summary>
    class function New(const ARunner: IAtlasVcsRunner; const AGit: string; ATimeoutMs: Cardinal;
      const ACancelled: TFunc<Boolean>): TGitCall; static;
    /// <summary>„git diff“ mit AArgs über AGit im Ordner AFolder, wenn der Aufrufer den Text des Unterschieds liest
    /// (TDiffReader): ohne externes Programm und mit den Vorsätzen „a/“ und „b/“.</summary>
    class function Patch(const AGit: TGitCall; const AFolder: string; const AArgs: TArray<string>): TToolResult;
      static;
  end;

implementation

uses
  Atlas.Common.History.Commits,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Encoding,
  Atlas.Text.Lines;

type
{$SCOPEDENUMS ON}
  /// <summary>Gründe, die nicht das Programm nennt.</summary>
  TGitCallText = (ToolMissing, NotStarted, TimedOut, Cancelled, TooLarge, ExitCode);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TGitCallText] of TAtlasText = (
    (De: '%s nicht gefunden'; En: '%s not found'),
    (De: '%s ließ sich nicht starten'; En: '%s could not be started'),
    (De: '%s lief länger als %d Sekunden und wurde beendet'; En: '%s ran for more than %d seconds and was stopped'),
    (De: '%s wurde abgebrochen'; En: '%s was cancelled'),
    (De: '%s gab zu viel aus und wurde beendet'; En: '%s wrote too much output and was stopped'),
    (De: 'Exit-Code %d'; En: 'exit code %d'));

/// <summary>Wie ARun von AExecutable endete, wenn nicht mit Exit-Code 0; sonst ''.</summary>
function ReasonOf(const ARun: TAtlasVcsRunResult; const AExecutable: string; ATimeoutMs: Cardinal): string;
begin
  Result := '';
  case ARun.Outcome of
    TAtlasVcsOutcome.Ok:
      if ARun.ExitCode <> 0 then
      begin
        Result := cTexts[TGitCallText.ExitCode].Fmt([ARun.ExitCode]);
      end;
    TAtlasVcsOutcome.ToolMissing:
      Result := cTexts[TGitCallText.ToolMissing].Fmt([AExecutable]);
    TAtlasVcsOutcome.TimedOut:
      Result := cTexts[TGitCallText.TimedOut].Fmt([ExtractFileName(AExecutable), Integer(ATimeoutMs div 1000)]);
    TAtlasVcsOutcome.Cancelled:
      Result := cTexts[TGitCallText.Cancelled].Fmt([ExtractFileName(AExecutable)]);
  else
    // Der Prozessläufer meldet sonst Failed oder MainThread: Das Programm lief nicht an.
    Result := cTexts[TGitCallText.NotStarted].Fmt([AExecutable]);
  end;
  if ARun.OutputTooLarge then
  begin
    Result := cTexts[TGitCallText.TooLarge].Fmt([ExtractFileName(AExecutable)]);
  end;
end;

{ TToolResult }

class function TToolResult.From(const ARun: TAtlasVcsRunResult; const AExecutable: string; ATimeoutMs: Cardinal):
  TToolResult;
begin
  Result := Default(TToolResult);
  Result.Outcome := ARun.Outcome;
  Result.ExitCode := ARun.ExitCode;
  if ARun.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Result.ExitCode := cNoExitCode;
  end;
  // Nicht TEncoding.UTF8: Das wirft in Delphi bei einer ANSI-Quelle (git show, git diff); ein BOM fällt weg.
  Result.Text := TTextEncodingProbe.DecodeMixedLines(ARun.Output);
  Result.ErrorText := ARun.ErrorText;
  Result.TooLarge := ARun.OutputTooLarge;
  Result.Reason := ReasonOf(ARun, AExecutable, ATimeoutMs);
  if (Result.Reason <> '') and (Trim(ARun.ErrorText) <> '') then
  begin
    Result.Reason := Result.Reason + ': ' + Trim(ARun.ErrorText);
  end;
end;

function TToolResult.Ok: Boolean;
begin
  Result := (Outcome = TAtlasVcsOutcome.Ok) and (ExitCode = 0);
end;

function TToolResult.Ok(out AText: string): Boolean;
begin
  Result := EndedWith([0], AText);
end;

function TToolResult.EndedWith(const AExitCodes: array of Integer; out AText: string): Boolean;
var
  mExitCode: Integer;
begin
  Result := False;
  for mExitCode in AExitCodes do
  begin
    Result := Result or ((Outcome = TAtlasVcsOutcome.Ok) and (ExitCode = mExitCode));
  end;
  AText := Reason;
  if Result then
  begin
    AText := Text;
  end;
end;

function TToolResult.Lines: TArray<string>;
var
  mIndex: Integer;
begin
  Result := TTextLines.SplitAtLineFeed(Text);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := TTextLines.StripTrailingCr(Result[mIndex]);
  end;
end;

{ TGitCalls }

class function TGitCalls.FixedOptions: TArray<string>;
begin
  Result := TArray<string>.Create('--no-optional-locks', '-c', 'core.quotepath=off', '-c', 'color.ui=false', '-c',
    'log.showSignature=false', '-c', 'i18n.logOutputEncoding=UTF-8');
end;

class function TGitCalls.RunTool(const ARunner: IAtlasVcsRunner; const AExecutable, AFolder: string;
  const AArgs: TArray<string>; ATimeoutMs: Cardinal): TToolResult;
begin
  Result := TToolResult.From(ARunner.Run(AExecutable, AArgs, AFolder, ATimeoutMs), AExecutable, ATimeoutMs);
end;

class function TGitCalls.Run(const ARunner: IAtlasVcsRunner; const AGit, AFolder: string;
  const AArgs: TArray<string>; ATimeoutMs: Cardinal): TToolResult;
begin
  Result := RunTool(ARunner, AGit, AFolder, FixedOptions + AArgs, ATimeoutMs);
end;

class function TGitCalls.New(const ARunner: IAtlasVcsRunner; const AGit: string; ATimeoutMs: Cardinal;
  const ACancelled: TFunc<Boolean>): TGitCall;
begin
  Result :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      if Assigned(ACancelled) and ACancelled() then
      begin
        Exit(TToolResult.From(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Cancelled, TToolResult.cNoExitCode, nil), AGit,
          ATimeoutMs));
      end;
      Result := Run(ARunner, AGit, AFolder, AArgs, ATimeoutMs);
    end;
end;

class function TGitCalls.Patch(const AGit: TGitCall; const AFolder: string; const AArgs: TArray<string>):
  TToolResult;
begin
  Result := AGit(AFolder, TArray<string>.Create('diff') + TSymbolCommits.PatchOptions + AArgs);
end;

initialization
  TAtlasTextTables.Add('Core.GitCall', cTexts);

end.
