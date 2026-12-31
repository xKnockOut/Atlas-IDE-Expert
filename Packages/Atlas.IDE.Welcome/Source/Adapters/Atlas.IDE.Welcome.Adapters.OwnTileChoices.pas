/// <summary>Auswahlquellen des Dialogs „Kachel bearbeiten“: Tracker, Befehlspalette und aktives Projekt.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Der Dialog kennt nur IAtlasOwnTileChoices; hier hängen der Tracker
/// (IAtlasIssueQueries) und die Befehle der Palette daran. Woher beides kommt, reicht der Aufrufer als
/// TAtlasOwnTileChoiceSources herein (IDE: Atlas.IDE.Welcome.Shell.OwnTileEditing).
/// - Den Tracker holt jeder Aufruf neu und merkt ihn sich nie: Sein Modul darf jederzeit gehen (Modulregel 2).
/// - Je Dialog ein eigenes Objekt; es merkt sich nur die Nummern seiner laufenden Anfragen.</remarks>
unit Atlas.IDE.Welcome.Adapters.OwnTileChoices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Woher die Auswahl kommt.</summary>
  TAtlasOwnTileChoiceSources = record
    /// <summary>Tracker, der gerade angemeldet ist; nil ohne.</summary>
    Tracker: TFunc<IAtlasIssueQueries>;
    /// <summary>Atlas-Befehle der Befehlspalette.</summary>
    Commands: TFunc<TArray<TAtlasCommand>>;
    /// <summary>Datei des aktiven Projekts; '' ohne.</summary>
    Project: TFunc<string>;
  end;

  /// <summary>Auswahl für einen Dialog.</summary>
  TAtlasOwnTileChoices = class(TInterfacedObject, IAtlasOwnTileChoices)
  private
    FSources: TAtlasOwnTileChoiceSources;
    /// <summary>Laufende Anfrage nach gespeicherten Suchen, 0 ohne.</summary>
    FSavedRun: Integer;
    /// <summary>Laufende Vorschau, 0 ohne.</summary>
    FPreviewRun: Integer;
    /// <summary>Anfrage ARun beim Tracker verwerfen und ihre Nummer vergessen.</summary>
    procedure Drop(var ARun: Integer);
  public
    /// <summary>Auswahl aus ASources; alle drei Quellen sind gesetzt.</summary>
    constructor Create(const ASources: TAtlasOwnTileChoiceSources);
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
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.IDE.Welcome.Core.CommandCaptions;

{ TAtlasOwnTileChoices }

constructor TAtlasOwnTileChoices.Create(const ASources: TAtlasOwnTileChoiceSources);
begin
  inherited Create;
  FSources := ASources;
end;

function TAtlasOwnTileChoices.TrackerAvailable: Boolean;
begin
  Result := FSources.Tracker() <> nil;
end;

function TAtlasOwnTileChoices.Connections: TArray<TAtlasIssueQueryConnection>;
var
  mTracker: IAtlasIssueQueries;
begin
  Result := nil;
  mTracker := FSources.Tracker();
  if mTracker <> nil then
  begin
    Result := mTracker.Connections;
  end;
end;

function TAtlasOwnTileChoices.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
var
  mTracker: IAtlasIssueQueries;
begin
  Result := nil;
  mTracker := FSources.Tracker();
  if mTracker <> nil then
  begin
    Result := mTracker.Queries(AConnection);
  end;
end;

function TAtlasOwnTileChoices.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Boolean;
var
  mTracker: IAtlasIssueQueries;
begin
  Drop(FSavedRun);
  mTracker := FSources.Tracker();
  if mTracker <> nil then
  begin
    FSavedRun := mTracker.LoadSaved(AConnection, ADone);
  end;
  Result := FSavedRun > 0;
end;

procedure TAtlasOwnTileChoices.Preview(const ATile: TAtlasOwnTile; const ADone: TAtlasIssueQueryDone);
var
  mTracker: IAtlasIssueQueries;
  mRequest: TAtlasIssueQueryRequest;
begin
  Drop(FPreviewRun);
  mTracker := FSources.Tracker();
  if mTracker = nil then
  begin
    Exit;
  end;
  mRequest := Default(TAtlasIssueQueryRequest);
  mRequest.Query.Name := ATile.Query;
  mRequest.Query.Connection := ATile.Connection;
  if ATile.SavedId <> '' then
  begin
    mRequest.Query.Kind := TAtlasIssueQueryKind.Saved;
    mRequest.Query.Id := ATile.SavedId;
  end;
  mRequest.Project := FSources.Project();
  mRequest.MaxItems := ATile.Rows;
  FPreviewRun := mTracker.Load(mRequest, ADone);
end;

procedure TAtlasOwnTileChoices.Drop(var ARun: Integer);
var
  mTracker: IAtlasIssueQueries;
begin
  if ARun > 0 then
  begin
    mTracker := FSources.Tracker();
    if mTracker <> nil then
    begin
      mTracker.Cancel(ARun);
    end;
  end;
  ARun := 0;
end;

procedure TAtlasOwnTileChoices.Forget;
begin
  Drop(FSavedRun);
  Drop(FPreviewRun);
end;

function TAtlasOwnTileChoices.Commands: TArray<TAtlasOwnTileCommand>;
var
  mCommand: TAtlasCommand;
  mChoice: TAtlasOwnTileCommand;
begin
  Result := nil;
  for mCommand in FSources.Commands() do
  begin
    mChoice.Id := mCommand.Id;
    mChoice.Caption := TAtlasOwnTileCommandCaptions.Plain(mCommand.Caption);
    if (mChoice.Id <> '') and (mChoice.Caption <> '') then
    begin
      Result := Result + [mChoice];
    end;
  end;
  TArray.Sort<TAtlasOwnTileCommand>(Result, TComparer<TAtlasOwnTileCommand>.Construct(
    function(const ALeft, ARight: TAtlasOwnTileCommand): Integer
    begin
      Result := AnsiCompareText(ALeft.Caption, ARight.Caption);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Id, ARight.Id);
      end;
    end));
end;

end.
