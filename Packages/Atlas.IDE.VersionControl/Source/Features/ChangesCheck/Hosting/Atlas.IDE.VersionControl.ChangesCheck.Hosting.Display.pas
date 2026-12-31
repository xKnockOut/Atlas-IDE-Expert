/// <summary>Darstellung der Prüfung der Änderungen (#2585) für ihren Ablauf: Statuszeile, Meldungen, Ergebnisliste und
/// Hinweis.</summary>
/// <remarks>Reicht Hosting.StatusLine, Hosting.Captions und Hosting.Texts hinter IAtlasChangesCheckDisplay weiter. Nur
/// im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Display;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

type
  /// <summary>IAtlasChangesCheckDisplay mit einer Statuszeile in der übergebenen Registry.</summary>
  TAtlasChangesCheckDisplay = class(TInterfacedObject, IAtlasChangesCheckDisplay)
  private
    FRegistry: IAtlasStatusRegistry;
  public
    /// <summary>Statuszeilen entstehen in ARegistry.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry);
    /// <inheritdoc/>
    function NewLine(const AAction: TProc): IAtlasChangesCheckStatusLine;
    /// <inheritdoc/>
    function NewsText(ANews: TAtlasChangesCheckNews): string;
    /// <inheritdoc/>
    function Failure(const AAnswer: TAtlasChangesCheckAnswer): string;
    /// <inheritdoc/>
    function Results(const AResult: TAtlasChangesCheckResult): TAtlasResultsItemList;
    /// <inheritdoc/>
    function Notice(const AResult: TAtlasChangesCheckResult): string;
  end;

implementation

uses
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.StatusLine,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

{ TAtlasChangesCheckDisplay }

constructor TAtlasChangesCheckDisplay.Create(const ARegistry: IAtlasStatusRegistry);
begin
  inherited Create;
  FRegistry := ARegistry;
end;

function TAtlasChangesCheckDisplay.NewLine(const AAction: TProc): IAtlasChangesCheckStatusLine;
begin
  Result := TAtlasChangesCheckStatusLine.Create(FRegistry, AAction);
end;

function TAtlasChangesCheckDisplay.NewsText(ANews: TAtlasChangesCheckNews): string;
const
  cTexts: array[TAtlasChangesCheckNews] of TAtlasChangesCheckTextId = (TAtlasChangesCheckTextId.NoWorkingCopy,
    TAtlasChangesCheckTextId.NoServer, TAtlasChangesCheckTextId.IndexLoading, TAtlasChangesCheckTextId.NoChanges,
    TAtlasChangesCheckTextId.NothingChecked, TAtlasChangesCheckTextId.ChangedMeanwhile,
    TAtlasChangesCheckTextId.Cancelled);
begin
  Result := TAtlasChangesCheckTexts.Text(cTexts[ANews]);
end;

function TAtlasChangesCheckDisplay.Failure(const AAnswer: TAtlasChangesCheckAnswer): string;
begin
  Result := TAtlasChangesCheckCaptions.Failure(AAnswer);
end;

function TAtlasChangesCheckDisplay.Results(const AResult: TAtlasChangesCheckResult): TAtlasResultsItemList;
begin
  Result := TAtlasChangesCheckCaptions.Results(AResult);
end;

function TAtlasChangesCheckDisplay.Notice(const AResult: TAtlasChangesCheckResult): string;
begin
  Result := TAtlasChangesCheckCaptions.Notice(AResult);
end;

end.
