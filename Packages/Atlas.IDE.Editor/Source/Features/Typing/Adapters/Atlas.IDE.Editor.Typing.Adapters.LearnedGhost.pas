/// <summary>Gelernte Vorschläge als Anbieter des Schattentexts: fragt den Server und meldet Antworten an die
/// Lernzähler.</summary>
/// <remarks>
/// Gelernte Vorschläge (#1890) als Anbieter des Schattentexts (IAtlasGhostProvider aus
/// Atlas.IDE.Base.Foundation.GhostSuggestions): schickt Puffer, Schwellen und Zuschläge aus den Lernzählern an
/// den Server (atlas.server.suggestNext) und meldet angenommene und abgelehnte Vorschläge an die Lernzähler. Sitzung
/// und Lernzähler reicht die Composition als TAtlasLearnedGhostHost herein; nur sie erzeugt den Anbieter. Prepare im
/// Hauptthread, die Arbeit danach im Hintergrund.</remarks>
unit Atlas.IDE.Editor.Typing.Adapters.LearnedGhost;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Contract.Suggestions,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  /// <summary>Zuschläge aus den Lernzählern der aktuellen Projektgruppe; False ohne Lernzähler.</summary>
  TAtlasLearnedAdjustOf = reference to function(AFromUsage: Boolean;
    out AAdjust: TArray<TAtlasLearnedAdjust>): Boolean;
  TAtlasLearnedIdEvent = reference to procedure(const AId: string);

  /// <summary>Was der Anbieter vom Editorteil braucht.</summary>
  TAtlasLearnedGhostHost = record
    /// <summary>Atlas an und suggestions.learned an?</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Laufende Sitzung oder nil.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Einstellungen suggestions.* (Schwellen).</summary>
    Suggestions: TAtlasSuggestionsFunc;
    AdjustOf: TAtlasLearnedAdjustOf;
    Accepted: TAtlasLearnedIdEvent;
    Rejected: TAtlasLearnedIdEvent;
  end;

  /// <summary>Vorschlag aus dem Index des Servers für den Schattentext (#1890).</summary>
  TAtlasLearnedGhostProvider = class(TInterfacedObject, IAtlasGhostProvider)
  private
    FHost: TAtlasLearnedGhostHost;
  public
    /// <summary>AHost bringt Sitzung, Lernzähler und Ereignisse aus der Composition.</summary>
    constructor Create(const AHost: TAtlasLearnedGhostHost);
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
    /// <inheritdoc/>
    procedure Accepted(const AProposal: TAtlasGhostProposal);
    /// <inheritdoc/>
    procedure Rejected(const AProposal: TAtlasGhostProposal);
    /// <summary>Vorschlag aus der Antwort des Servers.</summary>
    class function ProposalOf(const ASuggestion: TAtlasLearnedSuggestion): TAtlasGhostProposal; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Uris,
  Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions,
  Atlas.Plugin.Editor.Settings;

{ TAtlasLearnedGhostProvider }

constructor TAtlasLearnedGhostProvider.Create(const AHost: TAtlasLearnedGhostHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasLearnedGhostProvider.Enabled: Boolean;
begin
  Result := Assigned(FHost.Enabled) and FHost.Enabled();
end;

function TAtlasLearnedGhostProvider.Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
var
  mSuggestions: TAtlasSuggestionsValues;
  mSession: TLspSession;
  mArguments: string;
  mRequest: TAtlasLearnedRequest;
  mLine: Integer;
  mSettings: TAtlasPluginSettings;
begin
  Result := nil;
  mSession := nil;
  if Assigned(FHost.Session) then
  begin
    mSession := FHost.Session();
  end;
  if (mSession = nil) or not mSession.Initialized or not Assigned(FHost.AdjustOf) then
  begin
    Exit;
  end;
  mSettings := TAtlasEditorSettings.Current;
  mSuggestions := FHost.Suggestions();
  if not FHost.AdjustOf(mSettings.SuggestionsLearnFromUsage, mRequest.Adjust) then
  begin
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(AContext.FileName, AContext.Text);
  mRequest.Uri := TLspUris.FromPath(AContext.FileName);
  mRequest.Line := AContext.Line;
  mRequest.TabSize := AContext.TabSize;
  mRequest.InsertSpaces := AContext.InsertSpaces;
  mRequest.MinCount := mSuggestions.SuggestionsMinCount;
  mRequest.MinShare := mSuggestions.SuggestionsMinShare;
  mArguments := TAtlasLearnedSuggestions.SuggestArguments(mRequest);
  mLine := AContext.Line;
  Result :=
    function(out AProposal: TAtlasGhostProposal): Boolean
    var
      mValue: TJSONValue;
      mSuggestion: TAtlasLearnedSuggestion;
    begin
      AProposal := Default(TAtlasGhostProposal);
      try
        mValue := mSession.RunCommand(cAtlasLearnedSuggestCommand, mArguments, cAtlasLearnedTimeoutMs);
      except
        // Zeitlimit oder Fehler beim Tippen: kein Vorschlag, keine Meldung.
        on ELspClientError do
          Exit(False);
      end;
      try
        Result := TAtlasLearnedSuggestions.ReadSuggestion(mValue, mLine, mSuggestion);
      finally
        mValue.Free;
      end;
      if Result then
      begin
        AProposal := ProposalOf(mSuggestion);
      end;
    end;
end;

procedure TAtlasLearnedGhostProvider.Accepted(const AProposal: TAtlasGhostProposal);
begin
  if Assigned(FHost.Accepted) then
  begin
    FHost.Accepted(AProposal.Id);
  end;
end;

procedure TAtlasLearnedGhostProvider.Rejected(const AProposal: TAtlasGhostProposal);
begin
  if Assigned(FHost.Rejected) then
  begin
    FHost.Rejected(AProposal.Id);
  end;
end;

class function TAtlasLearnedGhostProvider.ProposalOf(const ASuggestion: TAtlasLearnedSuggestion):
  TAtlasGhostProposal;
var
  mEvidence: TAtlasLearnedEvidence;
  mLocation: TAtlasGhostLocation;
begin
  Result := Default(TAtlasGhostProposal);
  Result.Id := ASuggestion.Pattern.Id;
  Result.Lines := ASuggestion.Lines;
  Result.CursorLine := ASuggestion.CursorLine;
  Result.CursorCharacter := ASuggestion.CursorCharacter;
  Result.StatusText := TAtlasLearnedSuggestions.StatusText(ASuggestion.Pattern);
  Result.Hint := TAtlasLearnedSuggestions.HintText(ASuggestion.Pattern);
  for mEvidence in ASuggestion.Pattern.Evidence do
  begin
    mLocation.FileName := mEvidence.FileName;
    mLocation.Line := mEvidence.Line;
    Result.Locations := Result.Locations + [mLocation];
  end;
end;

end.
