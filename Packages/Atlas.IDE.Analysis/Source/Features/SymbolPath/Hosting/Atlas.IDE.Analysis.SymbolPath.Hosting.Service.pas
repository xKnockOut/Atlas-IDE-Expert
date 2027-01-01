/// <summary>Weg zwischen Symbolen in der IDE: Dialog, Vorschläge aus der Symbolsuche und Suche über
/// atlas.symbolPath.</summary>
/// <remarks>
/// Weg zwischen Symbolen (#1117) in der IDE:
/// - ShowDialog öffnet den Eingabedialog (Menü Atlas › Weg zwischen Symbolen …,
///   Befehlspalette Atlas.SymbolPath), ShowDialogFrom mit vorbelegtem „Von“
///   (Kontextmenü „Weg von hier nach …“ mit dem qualifizierten Namen am
///   Cursor). Die letzte Eingabe bleibt für den nächsten Aufruf stehen.
/// - Vorschläge im Dialog aus der Symbolsuche des Servers (workspace/symbol
///   mit kurzem Zeitlimit, wie „Symbol suchen“), als „Container.Name“.
/// - Die Suche geht als Befehl atlas.symbolPath für das aktive Projekt im
///   Hintergrund an den Server (Run wie beim Fenster „Atlas-Architektur“);
///   die Antwort liest TAtlasSymbolPathAnswer, gezeigt wird
///   sie im Ergebnisfenster als gezeichnete Kette. Eine ältere
///   Antwort nach einer neueren Anfrage fällt weg.
/// - „In Architekturkarte zeigen“ öffnet das Fenster „Atlas-Architektur“
///   (#1118) mit den Units des Wegs markiert; das verbindet die Shell.
/// - Befehl, Sitzung, Ergebnisfenster und ob die Architekturkarte läuft,
///   reicht die Shell als TAtlasSymbolPathServices herein (#3093).
/// - navigation.symbolPath aus (oder die Absturzsicherung „Weg zwischen
///   Symbolen“): Enabled = False, Menü, Palette und Kontextmenü blenden den
///   Befehl aus; ein Aufruf tut nichts.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.SymbolPath.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.SymbolPath.Model,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Dialog;

type
  /// <summary>Befehl im Hintergrund; ADone bekommt die Antwort ('' ohne); False, wenn er nicht abging.</summary>
  TAtlasSymbolPathRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Weg AAnswer mit Titel ATitle im Ergebnisfenster; AShowRoute: „In Architekturkarte zeigen“ anbieten.
  /// </summary>
  TAtlasSymbolPathShowPath = reference to procedure(const ATitle: string; const AAnswer: TAtlasSymbolPathAnswer;
    AShowRoute: Boolean);

  /// <summary>Dienste, die die Shell füllt.</summary>
  TAtlasSymbolPathServices = record
    Run: TAtlasSymbolPathRun;
    /// <summary>Laufende Sitzung für die Vorschläge oder nil.</summary>
    SessionOf: TFunc<TLspSession>;
    /// <summary>Meldung (zweites Argument) mit Titel (erstes) im Ergebnisfenster.</summary>
    ShowMessage: TProc<string, string>;
    ShowPath: TAtlasSymbolPathShowPath;
    /// <summary>Läuft das Fenster „Atlas-Architektur“?</summary>
    ArchitectureEnabled: TFunc<Boolean>;
  end;

  /// <summary>Suche „Weg zwischen Symbolen“ mit ihrem Dialog; gehört der Shell.</summary>
  TAtlasIdeSymbolPath = class
  private
    FServices: TAtlasSymbolPathServices;
    FLast: TAtlasSymbolPathRequestInput;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Schickt die Suche für das aktive Projekt an den Server; ohne Projekt nur eine Meldung.</summary>
    procedure Search(const AInput: TAtlasSymbolPathRequestInput);
    /// <summary>Vorschläge zum Muster APattern aus der Symbolsuche des Servers als „Container.Name“; nil ohne
    /// Sitzung.</summary>
    function Suggestions(const APattern: string): TArray<string>;
    /// <summary>Zeigt eine Meldung mit Titel ATitle über den Dienst ShowMessage, falls gesetzt.</summary>
    procedure ShowMessage(const ATitle, AText: string);
    /// <summary>Antwort der Suche zeigen: Weg, Fehler oder abgeschaltet.</summary>
    procedure ShowAnswer(const ATitle: string; AParsed: Boolean; const AAnswer: TAtlasSymbolPathAnswer);
  public
    /// <summary>AServices: Server, Sitzung und Ergebnisfenster von Base.</summary>
    constructor Create(const AServices: TAtlasSymbolPathServices);
    /// <summary>Noch laufende Antworten werden verworfen.</summary>
    destructor Destroy; override;
    /// <summary>navigation.symbolPath an und die Sicherung nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Öffnet den Dialog mit der letzten Eingabe.</summary>
    procedure ShowDialog;
    /// <summary>Dialog mit „Von“ = AFrom; der Fokus steht in „Nach“.</summary>
    procedure ShowDialogFrom(const AFrom: string);
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Client,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Suggestions;

const
  /// <summary>Der Server bricht nach vier Fünfteln von requestTimeoutMs selbst ab; das hier ist nur die Grenze
  /// für eine hängende Verbindung.</summary>
  cTimeoutMs = 120000;
  /// <summary>Beim Tippen: lieber keine Vorschläge als die IDE aufhalten.</summary>
  cSuggestTimeoutMs = 1500;

{ TAtlasIdeSymbolPath }

procedure TAtlasIdeSymbolPath.Search(const AInput: TAtlasSymbolPathRequestInput);
var
  mProject: IOTAProject;
  mTitle: string;
  mRequest: Integer;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mTitle := TAtlasSymbolPathSearchTexts.Fmt(TAtlasSymbolPathSearchTextId.SymbolPathTitle, [AInput.From, AInput.To_]);
  mProject := GetActiveProject;
  if (mProject = nil) or (mProject.FileName = '') then
  begin
    ShowMessage(mTitle,
      TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathNoProject));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  ShowMessage(mTitle,
    TAtlasSymbolPathSearchTexts.Fmt(TAtlasSymbolPathSearchTextId.SymbolPathSearching,
    [AInput.From, AInput.To_]));
  if not Assigned(FServices.Run) or not FServices.Run(TAtlasSymbolPathCommands.cCommand,
    TAtlasSymbolPathCommands.Arguments(TLspSession.PathToUri(mProject.FileName), AInput.From, AInput.To_,
      AInput.MaxSteps, AInput.All), cTimeoutMs,
    procedure(AAnswer: string)
    var
      Answer: TAtlasSymbolPathAnswer;
      Parsed: Boolean;
    begin
      Parsed := TAtlasSymbolPathAnswer.Parse(AAnswer, Answer);
      TAtlasMainThread.Queue(TAtlasFeature.SymbolPath,
        procedure
        begin
          if mAlive.Alive and (mRequest = FRequest) then
          begin
            ShowAnswer(mTitle, Parsed, Answer);
          end;
        end);
    end) then
  begin
    ShowMessage(mTitle,
      TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathNoServer));
  end;
end;

procedure TAtlasIdeSymbolPath.ShowAnswer(const ATitle: string; AParsed: Boolean;
  const AAnswer: TAtlasSymbolPathAnswer);
begin
  if not AParsed then
  begin
    ShowMessage(ATitle, TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathFailed));
  end
  else if not AAnswer.Enabled then
  begin
    ShowMessage(ATitle, TAtlasSymbolPathSearchTexts.Text(TAtlasSymbolPathSearchTextId.SymbolPathDisabled));
  end
  else if Assigned(FServices.ShowPath) then
  begin
    FServices.ShowPath(ATitle, AAnswer, Assigned(FServices.ArchitectureEnabled) and FServices.ArchitectureEnabled());
  end;
end;

function TAtlasIdeSymbolPath.Suggestions(const APattern: string): TArray<string>;
var
  mSession: TLspSession;
  mSymbols: TArray<TAtlasSymbol>;
begin
  Result := nil;
  mSession := nil;
  if Assigned(FServices.SessionOf) then
  begin
    mSession := FServices.SessionOf();
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  try
    mSymbols := mSession.WorkspaceSymbols(APattern, cSuggestTimeoutMs);
  except
    on ELspClientError do
      mSymbols := nil;
  end;
  Result := TAtlasSymbolPathCommands.Suggestions(mSymbols);
end;

procedure TAtlasIdeSymbolPath.ShowMessage(const ATitle, AText: string);
begin
  if Assigned(FServices.ShowMessage) then
  begin
    FServices.ShowMessage(ATitle, AText);
  end;
end;

constructor TAtlasIdeSymbolPath.Create(const AServices: TAtlasSymbolPathServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FServices := AServices;
  FLast.MaxSteps := TAtlasSymbolPathCommands.cDefaultSteps;
end;

destructor TAtlasIdeSymbolPath.Destroy;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  FAlive.Kill;
  inherited Destroy;
end;

class function TAtlasIdeSymbolPath.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.SymbolPath and not TAtlasGuard.Disabled(TAtlasFeature.SymbolPath);
end;

procedure TAtlasIdeSymbolPath.ShowDialog;
begin
  ShowDialogFrom(FLast.From);
end;

procedure TAtlasIdeSymbolPath.ShowDialogFrom(const AFrom: string);
var
  mInput: TAtlasSymbolPathRequestInput;
  mSuggest: TAtlasSymbolPathSuggest;
  mAlive: IAtlasRequestAlive;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mInput := FLast;
  mInput.From := AFrom;
  mAlive := FAlive;
  mSuggest :=
    function(const APattern: string): TArray<string>
    begin
      Result := nil;
      if mAlive.Alive then
      begin
        Result := Suggestions(APattern);
      end;
    end;
  // Wird das Modul bei offenem Dialog entladen, gibt es dieses Objekt danach nicht mehr.
  if not TAtlasSymbolPathDialog.Execute(mSuggest, mInput) or not mAlive.Alive then
  begin
    Exit;
  end;
  FLast := mInput;
  Search(mInput);
end;

end.
