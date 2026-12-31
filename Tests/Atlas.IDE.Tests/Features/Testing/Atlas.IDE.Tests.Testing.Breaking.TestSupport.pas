/// <summary>Testhilfe für die Ursachensuche: IDE, Serverwerkzeug und Fenster ohne RAD Studio (#3932, #4003).</summary>
unit Atlas.IDE.Tests.Testing.Breaking.TestSupport;

interface

uses
  System.Classes,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Tests.Testing.Internals.BreakingProgress,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Contract.Ide;

type
  /// <summary>Was die Suche an die IDE gegeben hat, und die Antworten der IDE.</summary>
  TBreakingStage = class
  private
    /// <summary>Meldungen in der Reihenfolge.</summary>
    FSaid: TStringList;
    /// <summary>Texte des Statusfelds in der Reihenfolge; „-“ = entfernt.</summary>
    FStatus: TStringList;
    /// <summary>Zeilen im Fenster „Atlas-Tests“ in der Reihenfolge; „-“ = keine.</summary>
    FInWindow: TStringList;
    /// <summary>Titel der gezeigten Unterschiede.</summary>
    FDiffs: TStringList;
  public
    /// <summary>Takt der laufenden Suche; nil, wenn keiner läuft.</summary>
    Tick: TProc;
    /// <summary>Tooltip des Statusfelds.</summary>
    Hint: string;
    /// <summary>Klick auf das Statusfeld mit Wahl des einen Eintrags.</summary>
    ClickStatus: TProc;
    /// <summary>Zuletzt gestartetes Werkzeug.</summary>
    Call: TAtlasServerToolCall;
    /// <summary>Zahl der Starts.</summary>
    Starts: Integer;
    /// <summary>Zahl der Abbrüche.</summary>
    Cancels: Integer;
    /// <summary>Zuletzt gezeigtes Ergebnis.</summary>
    Info: TAtlasBreakingInfo;
    /// <summary>Antworten auf die Ergebnisfenster in der Reihenfolge; danach Close.</summary>
    Choices: TArray<TAtlasBreakingChoice>;
    /// <summary>Antwort auf die Frage nach dem guten Stand; '' = Abbrechen.</summary>
    GoodState: string;
    /// <summary>Läuft, während ein Ergebnisfenster offen ist; nil = nichts.</summary>
    WhileOpen: TProc;
    /// <summary>Leere Bühne.</summary>
    constructor Create;
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Dienste des Fortschritts, die hier landen.</summary>
    function ProgressHooks: TAtlasBreakingProgressHooks;
    /// <summary>Statusfelder von TAtlasTestsHost, dazu Text, Platte und Bearbeitungseingang nach Bedarf, auf diese
    /// Bühne lenken.</summary>
    procedure UseHost;
    /// <summary>Fenster dieser Bühne.</summary>
    function NewWindows: IAtlasBreakingWindows;
    /// <summary>Werkzeug ACall als gestartet merken.</summary>
    function NewRun(const ACall: TAtlasServerToolCall): IAtlasServerToolRun;
    /// <summary>Meldungen.</summary>
    property Said: TStringList read FSaid;
    /// <summary>Texte des Statusfelds.</summary>
    property Status: TStringList read FStatus;
    /// <summary>Zeilen im Fenster „Atlas-Tests“.</summary>
    property InWindow: TStringList read FInWindow;
    /// <summary>Titel der gezeigten Unterschiede.</summary>
    property Diffs: TStringList read FDiffs;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host;

type
  /// <summary>Zeitgeber, dessen Takt der Test auslöst.</summary>
  TStageTicker = class(TInterfacedObject, IAtlasTestsTicker)
  private
    /// <summary>Bühne, die den Takt bekommt.</summary>
    FStage: TBreakingStage;
    /// <summary>Takt.</summary>
    FTick: TProc;
  public
    /// <summary>Zeitgeber mit dem Takt ATick auf AStage.</summary>
    constructor Create(AStage: TBreakingStage; const ATick: TProc);
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
  end;

  /// <summary>Laufendes Werkzeug, das Abbrüche zählt.</summary>
  TStageRun = class(TInterfacedObject, IAtlasServerToolRun)
  private
    /// <summary>Bühne, die zählt.</summary>
    FStage: TBreakingStage;
  public
    /// <summary>Werkzeug auf AStage.</summary>
    constructor Create(AStage: TBreakingStage);
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Fenster, die mit den Antworten der Bühne schließen.</summary>
  TStageWindows = class(TInterfacedObject, IAtlasBreakingWindows)
  private
    /// <summary>Bühne mit den Antworten.</summary>
    FStage: TBreakingStage;
  public
    /// <summary>Fenster auf AStage.</summary>
    constructor Create(AStage: TBreakingStage);
    /// <inheritdoc/>
    function Report(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
    /// <inheritdoc/>
    function AskGoodState(const ATitle, APrompt: string; var ARevision: string): Boolean;
    /// <inheritdoc/>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
  end;

/// <summary>AText, für nichts „-“.</summary>
function Shown(const AText: string): string;
begin
  Result := AText;
  if Result = '' then
  begin
    Result := '-';
  end;
end;

{ TStageTicker }

constructor TStageTicker.Create(AStage: TBreakingStage; const ATick: TProc);
begin
  inherited Create;
  FStage := AStage;
  FTick := ATick;
end;

procedure TStageTicker.Start;
begin
  FStage.Tick := FTick;
end;

procedure TStageTicker.Stop;
begin
  FStage.Tick := nil;
end;

{ TStageRun }

constructor TStageRun.Create(AStage: TBreakingStage);
begin
  inherited Create;
  FStage := AStage;
end;

procedure TStageRun.Cancel;
begin
  Inc(FStage.Cancels);
end;

{ TStageWindows }

constructor TStageWindows.Create(AStage: TBreakingStage);
begin
  inherited Create;
  FStage := AStage;
end;

function TStageWindows.Report(const AInfo: TAtlasBreakingInfo): TAtlasBreakingChoice;
begin
  FStage.Info := AInfo;
  if Assigned(FStage.WhileOpen) then
  begin
    FStage.WhileOpen();
  end;
  Result := TAtlasBreakingChoice.Close;
  if FStage.Choices <> nil then
  begin
    Result := FStage.Choices[0];
    Delete(FStage.Choices, 0, 1);
  end;
end;

function TStageWindows.AskGoodState(const ATitle, APrompt: string; var ARevision: string): Boolean;
begin
  Result := FStage.GoodState <> '';
  if Result then
  begin
    ARevision := FStage.GoodState;
  end;
end;

procedure TStageWindows.ShowDiff(const ATitle: string; const ALines: TArray<string>);
begin
  FStage.Diffs.Add(ATitle + '|' + string.Join('|', ALines));
end;

{ TBreakingStage }

constructor TBreakingStage.Create;
begin
  inherited Create;
  FSaid := TStringList.Create;
  FStatus := TStringList.Create;
  FInWindow := TStringList.Create;
  FDiffs := TStringList.Create;
end;

destructor TBreakingStage.Destroy;
begin
  FDiffs.Free;
  FInWindow.Free;
  FStatus.Free;
  FSaid.Free;
  inherited Destroy;
end;

function TBreakingStage.ProgressHooks: TAtlasBreakingProgressHooks;
begin
  Result.NewTicker :=
    function(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker
    begin
      Result := TStageTicker.Create(Self, ATick);
    end;
  Result.Popup :=
    procedure(const APoint: TPoint; const ACaption: string; const AChosen: TProc)
    begin
      FSaid.Add('Menü: ' + ACaption);
      AChosen();
    end;
  Result.ShowInWindow :=
    procedure(AText: string)
    begin
      FInWindow.Add(Shown(AText));
    end;
end;

procedure TBreakingStage.UseHost;
var
  mServices: TAtlasTestsHostServices;
begin
  mServices := Default(TAtlasTestsHostServices);
  mServices.SetStatusItem :=
    procedure(AExtra: TAtlasStatusExtra)
    begin
      FStatus.Add(Shown(AExtra.Text));
      Hint := AExtra.Hint;
      ClickStatus := nil;
      if AExtra.Text <> '' then
      begin
        ClickStatus :=
          procedure
          begin
            AExtra.OnContext(TPoint.Create(0, 0));
          end;
      end;
    end;
  TAtlasTestsHost.Use(mServices);
end;

function TBreakingStage.NewWindows: IAtlasBreakingWindows;
begin
  Result := TStageWindows.Create(Self);
end;

function TBreakingStage.NewRun(const ACall: TAtlasServerToolCall): IAtlasServerToolRun;
begin
  Call := ACall;
  Inc(Starts);
  Result := TStageRun.Create(Self);
end;

end.
