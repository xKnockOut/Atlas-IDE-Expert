unit Atlas.Tests.OwnTileChoices;

// Auswahl für den Dialog „Kachel bearbeiten“ aus festen Listen (#3807): Verbindungen „Firma“ (YouTrack) und „Hub“
// (GitHub), je Verbindung eine benannte Abfrage, „Firma“ mit gespeicherten Suchen. Antworten kommen erst, wenn der
// Test sie mit AnswerSaved und AnswerPreview auslöst.

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>IAtlasOwnTileChoices aus festen Listen; protokolliert die Vorschau-Anfragen.</summary>
  TFakeOwnTileChoices = class(TInterfacedObject, IAtlasOwnTileChoices)
  private
    FAvailable: Boolean;
    FSavedDone: TAtlasIssueQueryListDone;
    FPreviewDone: TAtlasIssueQueryDone;
    FPreviews: TArray<string>;
    FForgets: Integer;
  public
    constructor Create;
    /// <summary>Benannte Abfrage AName; AConnection '' = gilt für jede Verbindung.</summary>
    class function Named(const AName, AConnection: string): TAtlasIssueQueryRef; static;
    /// <summary>Gespeicherte Suche AId von „Firma“.</summary>
    class function Saved(const AId, AName, AOwner: string): TAtlasIssueQueryRef; static;
    /// <summary>Beantwortet die offene Frage nach gespeicherten Suchen; ohne offene Frage nichts.</summary>
    procedure AnswerSaved(const AQueries: TArray<TAtlasIssueQueryRef>);
    /// <summary>Beantwortet die offene Vorschau mit ATotal Treffern, der erste heißt ATL-412.</summary>
    procedure AnswerPreview(ATotal: Integer);
    /// <summary>Wartet eine Vorschau auf ihre Antwort?</summary>
    function PreviewOpen: Boolean;
    { IAtlasOwnTileChoices }
    /// <inheritdoc/>
    function TrackerAvailable: Boolean;
    /// <inheritdoc/>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <inheritdoc/>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <inheritdoc/>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Boolean;
    /// <inheritdoc/>
    procedure Preview(const ATile: TAtlasOwnTile; const ADone: TAtlasIssueQueryDone);
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasOwnTileCommand>;
    /// <summary>False: kein Tracker, keine Verbindungen.</summary>
    property Available: Boolean read FAvailable write FAvailable;
    /// <summary>Angefragte Vorschauen als „Verbindung/Abfrage/Kennung“.</summary>
    property Previews: TArray<string> read FPreviews;
    /// <summary>So oft kam Forget.</summary>
    property Forgets: Integer read FForgets;
  end;

implementation

{ TFakeOwnTileChoices }

constructor TFakeOwnTileChoices.Create;
begin
  inherited Create;
  FAvailable := True;
end;

class function TFakeOwnTileChoices.Named(const AName, AConnection: string): TAtlasIssueQueryRef;
begin
  Result := Default(TAtlasIssueQueryRef);
  Result.Kind := TAtlasIssueQueryKind.Named;
  Result.Name := AName;
  Result.Connection := AConnection;
end;

class function TFakeOwnTileChoices.Saved(const AId, AName, AOwner: string): TAtlasIssueQueryRef;
begin
  Result := Default(TAtlasIssueQueryRef);
  Result.Kind := TAtlasIssueQueryKind.Saved;
  Result.Id := AId;
  Result.Name := AName;
  Result.Connection := 'Firma';
  Result.Owner := AOwner;
end;

procedure TFakeOwnTileChoices.AnswerSaved(const AQueries: TArray<TAtlasIssueQueryRef>);
var
  mDone: TAtlasIssueQueryListDone;
begin
  mDone := FSavedDone;
  FSavedDone := nil;
  if Assigned(mDone) then
  begin
    mDone(AQueries);
  end;
end;

procedure TFakeOwnTileChoices.AnswerPreview(ATotal: Integer);
var
  mDone: TAtlasIssueQueryDone;
  mResult: TAtlasIssueQueryResult;
begin
  mDone := FPreviewDone;
  FPreviewDone := nil;
  if Assigned(mDone) then
  begin
    mResult := Default(TAtlasIssueQueryResult);
    mResult.Outcome := TAtlasIssueQueryOutcome.Loaded;
    mResult.Total := ATotal;
    SetLength(mResult.Items, 1);
    mResult.Items[0].Key := 'ATL-412';
    mResult.Items[0].Title := 'Crash';
    mDone(mResult);
  end;
end;

function TFakeOwnTileChoices.PreviewOpen: Boolean;
begin
  Result := Assigned(FPreviewDone);
end;

function TFakeOwnTileChoices.TrackerAvailable: Boolean;
begin
  Result := FAvailable;
end;

function TFakeOwnTileChoices.Connections: TArray<TAtlasIssueQueryConnection>;
begin
  Result := nil;
  if FAvailable then
  begin
    SetLength(Result, 2);
    Result[0].Name := 'Firma';
    Result[0].Provider := 'YouTrack';
    Result[1].Name := 'Hub';
    Result[1].Provider := 'GitHub';
  end;
end;

function TFakeOwnTileChoices.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
begin
  Result := nil;
  if FAvailable then
  begin
    Result := Result + [Named('Offen', '')];
    if (AConnection = '') or (AConnection = 'Hub') then
    begin
      Result := Result + [Named('Meine PRs', 'Hub')];
    end;
  end;
end;

function TFakeOwnTileChoices.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Boolean;
begin
  Result := FAvailable and (AConnection = 'Firma');
  if Result then
  begin
    FSavedDone := ADone;
  end;
end;

procedure TFakeOwnTileChoices.Preview(const ATile: TAtlasOwnTile; const ADone: TAtlasIssueQueryDone);
begin
  FPreviewDone := ADone;
  FPreviews := FPreviews + [ATile.Connection + '/' + ATile.Query + '/' + ATile.SavedId];
end;

procedure TFakeOwnTileChoices.Forget;
begin
  FSavedDone := nil;
  FPreviewDone := nil;
  Inc(FForgets);
end;

function TFakeOwnTileChoices.Commands: TArray<TAtlasOwnTileCommand>;
begin
  SetLength(Result, 2);
  Result[0].Id := 'Atlas.Build.All';
  Result[0].Caption := 'Alle Projekte bauen';
  Result[1].Id := 'Atlas.Board.Open';
  Result[1].Caption := 'Board öffnen';
end;

end.
