/// <summary>Nachgestellter Tracker für die Tests eigener Kacheln: merkt sich Anfragen, antwortet auf Zuruf.</summary>
unit Atlas.IDE.Welcome.Page.OwnTiles.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Mitschrift eines Tests: Einträge, durch „|“ getrennt.</summary>
  TOwnTileTestLog = class
  public
    /// <summary>AText an ALog hängen.</summary>
    class procedure Add(var ALog: string; const AText: string); static;
  end;

  /// <summary>Tracker, dessen Antworten der Test auslöst.</summary>
  TFakeIssueQueries = class(TInterfacedObject, IAtlasIssueQueries)
  private
    FRequests: TArray<TAtlasIssueQueryRequest>;
    FDones: TArray<TAtlasIssueQueryDone>;
    FCancelled: TArray<Integer>;
    FOpened: string;
    FRaise: Boolean;
    FTarget: string;
    FAccess: Integer;
  public
    /// <summary>Antwort AResult auf die Anfrage ARun (ab 1), auch wenn sie verworfen ist.</summary>
    procedure Answer(ARun: Integer; const AResult: TAtlasIssueQueryResult);
    /// <summary>Geladene Antwort mit ACount von ATotal Treffern „K-1“ …</summary>
    class function Loaded(ACount, ATotal: Integer): TAtlasIssueQueryResult; static;
    /// <summary>Fehler AOutcome mit dem Text AText.</summary>
    class function Failure(AOutcome: TAtlasIssueQueryOutcome; const AText: string): TAtlasIssueQueryResult; static;
    { IAtlasIssueQueries }
    /// <inheritdoc/>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <inheritdoc/>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <inheritdoc/>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <inheritdoc/>
    procedure Cancel(ARun: Integer);
    /// <inheritdoc/>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <inheritdoc/>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <inheritdoc/>
    function AccessNumber: Integer;
    /// <summary>Gespeicherte Token bisher; AccessNumber.</summary>
    property Access: Integer read FAccess write FAccess;
    /// <summary>Wohin die Abfragen gerade zeigen, z. B. ihr Text in den Einstellungen; Teil von Fingerprint.</summary>
    property Target: string read FTarget write FTarget;
    /// <summary>Bisherige Anfragen.</summary>
    property Requests: TArray<TAtlasIssueQueryRequest> read FRequests;
    /// <summary>Verworfene Anfragen.</summary>
    property Cancelled: TArray<Integer> read FCancelled;
    /// <summary>Geöffnete Issues als „Abfrage:Kennung“, durch Komma getrennt.</summary>
    property Opened: string read FOpened;
    /// <summary>Load und Fingerprint werfen eine Ausnahme.</summary>
    property RaiseOnLoad: Boolean read FRaise write FRaise;
  end;

  /// <summary>Quelle einer Kachel, die Aufrufe mitschreibt; Angaben setzt der Test.</summary>
  TFakeOwnTile = class(TInterfacedObject, IAtlasOwnTileSource)
  private
    FHits: TAtlasOwnTileHits;
    FButtons: TArray<TAtlasOwnTileButtonInfo>;
    FLog: string;
    FViews: Integer;
    /// <summary>AText an das Protokoll hängen.</summary>
    procedure Note(const AText: string);
  public
    /// <summary>Die Kachel.</summary>
    Tile_: TAtlasOwnTile;
    /// <summary>Zahlen des Projekts.</summary>
    Numbers_: TAtlasOwnTileNumbers;
    /// <summary>Gibt es „Bearbeiten …“?</summary>
    Editable: Boolean;
    /// <summary>Stand der Abfrage: ACount von ATotal Treffern „K-1“ …</summary>
    procedure SetHits(APhase: TAtlasOwnTilePhase; ACount, ATotal: Integer);
    /// <summary>Knopf anhängen.</summary>
    procedure AddButton(const ACaption, ATarget: string; AKnown: Boolean);
    { IAtlasOwnTileSource }
    /// <inheritdoc/>
    function Tile: TAtlasOwnTile;
    /// <inheritdoc/>
    function Hits: TAtlasOwnTileHits;
    /// <inheritdoc/>
    function Numbers: TAtlasOwnTileNumbers;
    /// <inheritdoc/>
    function Buttons: TArray<TAtlasOwnTileButtonInfo>;
    /// <inheritdoc/>
    function NowUtc: TDateTime;
    /// <inheritdoc/>
    function CanEdit: Boolean;
    /// <inheritdoc/>
    procedure Edit;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure OpenIssue(const AKey: string);
    /// <inheritdoc/>
    procedure PressButton(AIndex: Integer);
    /// <inheritdoc/>
    function IssueUrl(const AKey: string): string;
    /// <inheritdoc/>
    procedure OpenWeb(const AUrl: string);
    /// <inheritdoc/>
    procedure ToggleTask(ATask: Integer; const AText: string);
    /// <inheritdoc/>
    function ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
    /// <inheritdoc/>
    procedure ViewGone(AView: Integer);
    /// <summary>Bisherige Aufrufe, durch „|“ getrennt.</summary>
    property Log: string read FLog;
  end;

implementation

{ TFakeIssueQueries }

procedure TFakeIssueQueries.Answer(ARun: Integer; const AResult: TAtlasIssueQueryResult);
var
  mDone: TAtlasIssueQueryDone;
begin
  mDone := FDones[ARun - 1];
  mDone(AResult);
end;

class function TFakeIssueQueries.Loaded(ACount, ATotal: Integer): TAtlasIssueQueryResult;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := TAtlasIssueQueryOutcome.Loaded;
  Result.Total := ATotal;
  SetLength(Result.Items, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Items[mIndex].Key := 'K-' + IntToStr(mIndex + 1);
    Result.Items[mIndex].Title := 'Titel ' + IntToStr(mIndex + 1);
  end;
end;

class function TFakeIssueQueries.Failure(AOutcome: TAtlasIssueQueryOutcome;
  const AText: string): TAtlasIssueQueryResult;
begin
  Result := Default(TAtlasIssueQueryResult);
  Result.Outcome := AOutcome;
  Result.ErrorText := AText;
end;

function TFakeIssueQueries.Connections: TArray<TAtlasIssueQueryConnection>;
begin
  Result := nil;
end;

function TFakeIssueQueries.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
begin
  Result := nil;
end;

function TFakeIssueQueries.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
begin
  Result := 0;
end;

function TFakeIssueQueries.Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
begin
  if FRaise then
  begin
    raise EInvalidOpException.Create('Tracker kaputt');
  end;
  FRequests := FRequests + [ARequest];
  SetLength(FDones, Length(FDones) + 1);
  FDones[High(FDones)] := ADone;
  Result := Length(FRequests);
end;

procedure TFakeIssueQueries.Cancel(ARun: Integer);
begin
  FCancelled := FCancelled + [ARun];
end;

procedure TFakeIssueQueries.Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
begin
  if FOpened <> '' then
  begin
    FOpened := FOpened + ',';
  end;
  FOpened := FOpened + ARequest.Query.Name + ':' + AKey;
end;

function TFakeIssueQueries.Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
begin
  if FRaise then
  begin
    raise EInvalidOpException.Create('Tracker kaputt');
  end;
  Result := ARequest.Query.Name + '=' + FTarget;
end;

function TFakeIssueQueries.AccessNumber: Integer;
begin
  Result := FAccess;
end;

{ TOwnTileTestLog }

class procedure TOwnTileTestLog.Add(var ALog: string; const AText: string);
begin
  if ALog <> '' then
  begin
    ALog := ALog + '|';
  end;
  ALog := ALog + AText;
end;

{ TFakeOwnTile }

procedure TFakeOwnTile.Note(const AText: string);
begin
  TOwnTileTestLog.Add(FLog, AText);
end;

procedure TFakeOwnTile.SetHits(APhase: TAtlasOwnTilePhase; ACount, ATotal: Integer);
begin
  FHits := Default(TAtlasOwnTileHits);
  FHits.Phase := APhase;
  FHits.Items := TFakeIssueQueries.Loaded(ACount, ATotal).Items;
  FHits.Total := ATotal;
  FHits.LoadedAt := NowUtc;
  FHits.ErrorText := 'HTTP 404';
end;

procedure TFakeOwnTile.AddButton(const ACaption, ATarget: string; AKnown: Boolean);
var
  mButton: TAtlasOwnTileButtonInfo;
begin
  mButton.Caption := ACaption;
  mButton.Target := ATarget;
  mButton.Known := AKnown;
  SetLength(FButtons, Length(FButtons) + 1);
  FButtons[High(FButtons)] := mButton;
end;

function TFakeOwnTile.Tile: TAtlasOwnTile;
begin
  Result := Tile_;
end;

function TFakeOwnTile.Hits: TAtlasOwnTileHits;
begin
  Result := FHits;
end;

function TFakeOwnTile.Numbers: TAtlasOwnTileNumbers;
begin
  Result := Numbers_;
end;

function TFakeOwnTile.Buttons: TArray<TAtlasOwnTileButtonInfo>;
begin
  Result := Copy(FButtons);
end;

function TFakeOwnTile.NowUtc: TDateTime;
begin
  Result := EncodeDate(2026, 12, 22);
end;

function TFakeOwnTile.CanEdit: Boolean;
begin
  Result := Editable;
end;

procedure TFakeOwnTile.Edit;
begin
  Note('Bearbeiten');
end;

procedure TFakeOwnTile.Refresh;
begin
  Note('Aktualisieren');
end;

procedure TFakeOwnTile.OpenIssue(const AKey: string);
begin
  Note('Issue ' + AKey);
end;

procedure TFakeOwnTile.PressButton(AIndex: Integer);
begin
  Note('Knopf ' + IntToStr(AIndex));
end;

function TFakeOwnTile.IssueUrl(const AKey: string): string;
begin
  Result := 'https://tracker.example.com/' + AKey;
end;

procedure TFakeOwnTile.OpenWeb(const AUrl: string);
begin
  Note('Web ' + AUrl);
end;

procedure TFakeOwnTile.ToggleTask(ATask: Integer; const AText: string);
begin
  Note('Kästchen ' + IntToStr(ATask) + ' in ' + AText);
end;

function TFakeOwnTile.ViewPlaced(const AVisible: TAtlasOwnTileVisible): Integer;
begin
  Note('hängt');
  Inc(FViews);
  Result := FViews;
end;

procedure TFakeOwnTile.ViewGone(AView: Integer);
begin
  Note('fort ' + IntToStr(AView));
end;

end.
