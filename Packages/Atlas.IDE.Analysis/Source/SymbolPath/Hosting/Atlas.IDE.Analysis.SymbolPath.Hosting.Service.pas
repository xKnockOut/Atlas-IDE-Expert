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
///   Hintergrund an den Server (ARun wie beim Fenster „Atlas-Architektur“);
///   die Antwort liest TAtlasSymbolPathAnswer noch im Hintergrund, gezeigt wird
///   im Hauptthread im Ergebnisfenster als gezeichnete Kette. Eine ältere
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

  TAtlasIdeSymbolPath = class
  private class var
    FServices: TAtlasSymbolPathServices;
    FLast: TAtlasSymbolPathRequestInput;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    FInstalled: Boolean;
  private
    /// <summary>Schickt die Suche für das aktive Projekt an den Server; ohne Projekt nur eine Meldung.</summary>
    class procedure Search(const AInput: TAtlasSymbolPathRequestInput); static;
    /// <summary>Vorschläge zum Muster APattern aus der Symbolsuche des Servers als „Container.Name“; nil ohne
    /// Sitzung.</summary>
    class function Suggestions(const APattern: string): TArray<string>; static;
    /// <summary>Zeigt eine Meldung mit Titel ATitle über den Dienst ShowMessage, falls gesetzt.</summary>
    class procedure ShowMessage(const ATitle, AText: string); static;
    /// <summary>Antwort der Suche zeigen: Weg, Fehler oder abgeschaltet.</summary>
    class procedure ShowAnswer(const ATitle: string; AParsed: Boolean; const AAnswer: TAtlasSymbolPathAnswer); static;
  public
    /// <summary>Richtet den Dienst mit den Diensten AServices ein und setzt die letzte Eingabe zurück.</summary>
    class procedure Install(const AServices: TAtlasSymbolPathServices); static;
    /// <summary>Löst die Dienste; noch laufende Antworten werden verworfen.</summary>
    class procedure Uninstall; static;
    /// <summary>navigation.symbolPath an und die Sicherung nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Öffnet den Dialog mit der letzten Eingabe.</summary>
    class procedure ShowDialog; static;
    /// <summary>Dialog mit „Von“ = AFrom; der Fokus steht in „Nach“.</summary>
    class procedure ShowDialogFrom(const AFrom: string); static;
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

class procedure TAtlasIdeSymbolPath.Search(const AInput: TAtlasSymbolPathRequestInput);
var
  mProject: IOTAProject;
  mTitle: string;
  mRequest: Integer;
begin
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
          if FInstalled and (mRequest = FRequest) then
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

class procedure TAtlasIdeSymbolPath.ShowAnswer(const ATitle: string; AParsed: Boolean;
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

class function TAtlasIdeSymbolPath.Suggestions(const APattern: string): TArray<string>;
var
  mSession: TLspSession;
  mSymbols: TArray<TAtlasSymbol>;
  mSymbol: TAtlasSymbol;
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
  for mSymbol in mSymbols do
  begin
    Result := Result + [TAtlasSymbolPathCommands.QualifiedName(mSymbol.Name, mSymbol.Container)];
  end;
end;

class procedure TAtlasIdeSymbolPath.ShowMessage(const ATitle, AText: string);
begin
  if Assigned(FServices.ShowMessage) then
  begin
    FServices.ShowMessage(ATitle, AText);
  end;
end;

class procedure TAtlasIdeSymbolPath.Install(const AServices: TAtlasSymbolPathServices);
begin
  FServices := AServices;
  FLast := Default(TAtlasSymbolPathRequestInput);
  FLast.MaxSteps := TAtlasSymbolPathCommands.cDefaultSteps;
  FInstalled := True;
end;

class procedure TAtlasIdeSymbolPath.Uninstall;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  Inc(FRequest);
  FInstalled := False;
  FServices := Default(TAtlasSymbolPathServices);
end;

class function TAtlasIdeSymbolPath.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.SymbolPath and not TAtlasGuard.Disabled(TAtlasFeature.SymbolPath);
end;

class procedure TAtlasIdeSymbolPath.ShowDialog;
begin
  ShowDialogFrom(FLast.From);
end;

class procedure TAtlasIdeSymbolPath.ShowDialogFrom(const AFrom: string);
var
  mInput: TAtlasSymbolPathRequestInput;
  mSuggest: TAtlasSymbolPathSuggest;
begin
  if not FInstalled or not Enabled then
  begin
    Exit;
  end;
  mInput := FLast;
  mInput.From := AFrom;
  mSuggest :=
    function(const APattern: string): TArray<string>
    begin
      Result := Suggestions(APattern);
    end;
  if not TAtlasSymbolPathDialog.Execute(mSuggest, mInput) then
  begin
    Exit;
  end;
  FLast := mInput;
  Search(mInput);
end;

end.
