/// <summary>Stand der Projektdateien vor den Änderungen (#561): letzter Commit, sonst der Stand beim Öffnen.</summary>
/// <remarks>
/// RememberOpened hält den Text jedes Projekts fest, sobald es zum ersten Mal offen ist. Load fragt zuerst die
/// Versionsverwaltung im Hintergrund (Git HEAD, SVN BASE); kennt sie die Datei nicht oder gibt es keine, gilt das
/// Festgehaltene. Der Zugriff auf IDE und Versionsverwaltung kommt als Methodenreferenzen herein. Der Rückruf hält das
/// Objekt, bis die Antwort da ist.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Providers.Baseline;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  /// <summary>Merkt den Stand beim Öffnen und wählt den Stand davor.</summary>
  TAtlasProjectBaselines = class(TInterfacedObject, IAtlasProjectBaselines)
  private
    FLogic: IAtlasProjectChangesLogic;
    FAccess: TAtlasProjectBaselineAccess;
    /// <summary>Text jeder Projektdatei, als sie zuerst offen war, je Schlüssel des Pfads.</summary>
    FOpened: TDictionary<string, string>;
    /// <summary>Stand davor aus dem Festgehaltenen; Found = False, wenn das Projekt nie offen war.</summary>
    function OpenedBaseline(const AProject: string): TAtlasProjectBaseline;
    /// <summary>AText als Stand aus der Versionsverwaltung, wenn AFound, sonst das Festgehaltene.</summary>
    function Chosen(const AProject: string; AFound: Boolean; const AText: string): TAtlasProjectBaseline;
  public
    /// <summary>ALogic macht aus Bytes den Text, AAccess greift auf IDE und Versionsverwaltung zu.</summary>
    constructor Create(const ALogic: IAtlasProjectChangesLogic; const AAccess: TAtlasProjectBaselineAccess);
    /// <summary>Gibt das Festgehaltene frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure RememberOpened;
    /// <inheritdoc/>
    procedure Load(const AProject: string; const ADone: TProc<TAtlasProjectBaseline>);
  end;

implementation

uses
  Atlas.Text.PathKeys;

/// <summary>Stand im Repository; False, wenn es ihn nicht gibt oder er leer ist. Läuft im Hintergrund.</summary>
function CommittedText(const ALogic: IAtlasProjectChangesLogic; const ACommitted: TAtlasProjectCommittedBytes;
  const AProject: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := ACommitted(AProject, mBytes);
  if Result then
  begin
    AText := ALogic.TextOfBytes(mBytes);
    Result := AText <> '';
  end;
end;

{ TAtlasProjectBaselines }

constructor TAtlasProjectBaselines.Create(const ALogic: IAtlasProjectChangesLogic;
  const AAccess: TAtlasProjectBaselineAccess);
begin
  inherited Create;
  FLogic := ALogic;
  FAccess := AAccess;
  FOpened := TDictionary<string, string>.Create;
end;

destructor TAtlasProjectBaselines.Destroy;
begin
  FOpened.Free;
  inherited Destroy;
end;

procedure TAtlasProjectBaselines.RememberOpened;
var
  mProject, mText: string;
begin
  for mProject in FAccess.Projects() do
  begin
    if not FOpened.ContainsKey(TPathKeys.KeyOf(mProject)) and FAccess.Text(mProject, mText) and (mText <> '') then
    begin
      FOpened.Add(TPathKeys.KeyOf(mProject), mText);
    end;
  end;
end;

function TAtlasProjectBaselines.OpenedBaseline(const AProject: string): TAtlasProjectBaseline;
begin
  Result := Default(TAtlasProjectBaseline);
  Result.Source := TAtlasProjectBaselineSource.Opened;
  Result.Found := FOpened.TryGetValue(TPathKeys.KeyOf(AProject), Result.Text);
end;

function TAtlasProjectBaselines.Chosen(const AProject: string; AFound: Boolean;
  const AText: string): TAtlasProjectBaseline;
begin
  if not AFound then
  begin
    Result := OpenedBaseline(AProject);
    Exit;
  end;
  Result := Default(TAtlasProjectBaseline);
  Result.Found := True;
  Result.Text := AText;
  Result.Source := TAtlasProjectBaselineSource.Commit;
end;

procedure TAtlasProjectBaselines.Load(const AProject: string; const ADone: TProc<TAtlasProjectBaseline>);
var
  mKeep: IAtlasProjectBaselines;
  mLogic: IAtlasProjectChangesLogic;
  mCommitted: TAtlasProjectCommittedBytes;
  mFound: Boolean;
  mText: string;
begin
  // Der Rückruf kommt später; bis dahin hält er das Objekt.
  mKeep := Self;
  mLogic := FLogic;
  mCommitted := FAccess.Committed;
  mFound := False;
  mText := '';
  if FAccess.Background(
    procedure
    begin
      mFound := CommittedText(mLogic, mCommitted, AProject, mText);
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        ADone(Chosen(AProject, mFound, mText));
      end;
    end) then
  begin
    Exit;
  end;
  ADone(OpenedBaseline(AProject));
end;

end.
