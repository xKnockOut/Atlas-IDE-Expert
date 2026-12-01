unit Atlas.IDE.Analysis.SymbolPath.Hosting.Service;

// Weg zwischen Symbolen (#1117) in der IDE:
// - ShowDialog öffnet den Eingabedialog (Menü Atlas › Weg zwischen Symbolen …,
//   Befehlspalette Atlas.SymbolPath), ShowDialogFrom mit vorbelegtem „Von“
//   (Kontextmenü „Weg von hier nach …“ mit dem qualifizierten Namen am
//   Cursor). Die letzte Eingabe bleibt für den nächsten Aufruf stehen.
// - Vorschläge im Dialog aus der Symbolsuche des Servers (workspace/symbol
//   mit kurzem Zeitlimit, wie „Symbol suchen“), als „Container.Name“.
// - Die Suche geht als Befehl atlas.symbolPath für das aktive Projekt im
//   Hintergrund an den Server (ARun wie beim Fenster „Atlas-Architektur“);
//   die Antwort liest TAtlasSymbolPathAnswer noch im Hintergrund, gezeigt wird
//   im Hauptthread im Ergebnisfenster als gezeichnete Kette. Eine ältere
//   Antwort nach einer neueren Anfrage fällt weg.
// - „In Architekturkarte zeigen“ öffnet das Fenster „Atlas-Architektur“
//   (#1118) mit den Units des Wegs markiert.
// - navigation.symbolPath aus (oder die Absturzsicherung „Weg zwischen
//   Symbolen“): Enabled = False, Menü, Palette und Kontextmenü blenden den
//   Befehl aus; ein Aufruf tut nichts.
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Dialog,
  Atlas.IDE.Analysis.Architecture.Hosting.Service;

type
  TAtlasIdeSymbolPath = class
  private class var
    FRun: TAtlasArchitectureRun;
    FSessionOf: TFunc<TLspSession>;
    FLast: TAtlasSymbolPathRequestInput;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    FInstalled: Boolean;
  private
    class procedure Search(const AInput: TAtlasSymbolPathRequestInput); static;
    class function Suggestions(const APattern: string): TArray<string>; static;
  public
    /// <summary>ARun: Befehl im Hintergrund; ASessionOf: laufende Sitzung für die Vorschläge oder nil.</summary>
    class procedure Install(const ARun: TAtlasArchitectureRun; const ASessionOf: TFunc<TLspSession>); static;
    class procedure Uninstall; static;
    /// <summary>navigation.symbolPath an und die Sicherung nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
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
  Atlas.Core.SymbolPath.Model,
  Atlas.IDE.Analysis.SymbolPath.Hosting.Strings,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Foundation.ResultsWindow,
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
  mTitle := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathTitle, [AInput.From, AInput.To_]);
  mProject := GetActiveProject;
  if (mProject = nil) or (mProject.FileName = '') then
  begin
    TAtlasIdeResultsWindow.ShowSymbolPathMessage(mTitle,
      TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathNoProject));
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  TAtlasIdeResultsWindow.ShowSymbolPathMessage(mTitle,
    TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathSearching,
    [AInput.From, AInput.To_]));
  if not Assigned(FRun) or not FRun(TAtlasSymbolPathCommands.cCommand,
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
          if not FInstalled or (mRequest <> FRequest) then
          begin
            Exit;
          end;
          if not Parsed then
          begin
            TAtlasIdeResultsWindow.ShowSymbolPathMessage(mTitle,
              TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathFailed));
          end
          else if not Answer.Enabled then
          begin
            TAtlasIdeResultsWindow.ShowSymbolPathMessage(mTitle,
              TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathDisabled));
          end
          else
          begin
            TAtlasIdeResultsWindow.ShowSymbolPath(mTitle, Answer, TAtlasIdeArchitecture.Enabled);
          end;
        end);
    end) then
  begin
    TAtlasIdeResultsWindow.ShowSymbolPathMessage(mTitle,
      TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathNoServer));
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
  if Assigned(FSessionOf) then
  begin
    mSession := FSessionOf();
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

class procedure TAtlasIdeSymbolPath.Install(const ARun: TAtlasArchitectureRun;
  const ASessionOf: TFunc<TLspSession>);
begin
  FRun := ARun;
  FSessionOf := ASessionOf;
  FLast := Default(TAtlasSymbolPathRequestInput);
  FLast.MaxSteps := TAtlasSymbolPathCommands.cDefaultSteps;
  FInstalled := True;
  TAtlasIdeResultsWindow.OnShowRoute :=
    procedure(const AUnits: TArray<string>)
    begin
      TAtlasGuard.Run(TAtlasFeature.SymbolPath,
        procedure
        begin
          TAtlasIdeArchitecture.ShowRoute(AUnits);
        end);
    end;
end;

class procedure TAtlasIdeSymbolPath.Uninstall;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  Inc(FRequest);
  FInstalled := False;
  FRun := nil;
  FSessionOf := nil;
  TAtlasIdeResultsWindow.OnShowRoute := nil;
end;

class function TAtlasIdeSymbolPath.Enabled: Boolean;
begin
  Result := TAtlasIdeSettings.Current.SymbolPath and not TAtlasGuard.Disabled(TAtlasFeature.SymbolPath);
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
