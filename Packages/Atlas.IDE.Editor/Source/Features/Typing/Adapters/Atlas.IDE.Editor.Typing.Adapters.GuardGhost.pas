/// <summary>Freigabe absichern als Anbieter des Schattentexts: schlägt nach X := TKlasse.Create; den try-Block
/// vor.</summary>
/// <remarks>
/// Freigabe absichern als Anbieter des Schattentexts (#3254, IAtlasGhostProvider aus
/// Atlas.IDE.Base.Foundation.GhostSuggestions): fragt nach Enter hinter "X := TKlasse.Create;" die Vervollständigung
/// des Servers mit dem Auslöser Zeilenende und zeigt deren Absicherung als Block. Die Sitzung reicht die Composition
/// herein; nur sie erzeugt den Anbieter. Prepare im Hauptthread, die Anfrage danach im Hintergrund.</remarks>
unit Atlas.IDE.Editor.Typing.Adapters.GuardGhost;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.Suggestions,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  TAtlasGuardGhostProvider = class(TInterfacedObject, IAtlasGhostProvider)
  private
    FSession: TFunc<TLspSession>;
    FSuggestions: TAtlasSuggestionsFunc;
  public
    /// <summary>ASession liefert die laufende Sitzung oder nil, ASuggestions die Einstellungen suggestions.*.</summary>
    constructor Create(const ASession: TFunc<TLspSession>; const ASuggestions: TAtlasSuggestionsFunc);
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
    /// <inheritdoc/>
    procedure Accepted(const AProposal: TAtlasGhostProposal);
    /// <inheritdoc/>
    procedure Rejected(const AProposal: TAtlasGhostProposal);
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Typing.Internals.GuardGhost;

const
  /// <summary>Wartezeit auf den Server; danach kein Vorschlag.</summary>
  cTimeoutMs = 2000;

{ TAtlasGuardGhostProvider }

constructor TAtlasGuardGhostProvider.Create(const ASession: TFunc<TLspSession>;
  const ASuggestions: TAtlasSuggestionsFunc);
begin
  inherited Create;
  FSession := ASession;
  FSuggestions := ASuggestions;
end;

function TAtlasGuardGhostProvider.Enabled: Boolean;
begin
  Result := TAtlasEditorSettings.Current.Enabled and FSuggestions().SuggestionsGuard;
end;

function TAtlasGuardGhostProvider.Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
var
  mSession: TLspSession;
  mUse: ILspSessionUse;
  mFileName: string;
  mLine: Integer;
begin
  Result := nil;
  if not TAtlasGuardGhost.Candidate(AContext.Text, AContext.Line) or not Assigned(FSession) then
  begin
    Exit;
  end;
  mSession := FSession();
  if (mSession = nil) or not mSession.Initialized then
  begin
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(AContext.FileName, AContext.Text);
  mUse := mSession.Use;
  mFileName := AContext.FileName;
  mLine := AContext.Line;
  Result :=
    function(out AProposal: TAtlasGhostProposal): Boolean
    var
      mValue: TJSONValue;
    begin
      AProposal := Default(TAtlasGhostProposal);
      try
        mUse.Enter;
        try
          mValue := mSession.Completion(mFileName, mLine, 0, cTimeoutMs, #10, nil);
        finally
          mUse.Leave;
        end;
      except
        // Zeitlimit oder Fehler beim Tippen: kein Vorschlag, keine Meldung.
        on ELspClientError do
          Exit(False);
      end;
      try
        Result := TAtlasGuardGhost.ProposalOf(mValue, mLine, AProposal);
      finally
        mValue.Free;
      end;
    end;
end;

procedure TAtlasGuardGhostProvider.Accepted(const AProposal: TAtlasGhostProposal);
begin
  // Nichts zu lernen: Die Absicherung folgt festen Regeln.
end;

procedure TAtlasGuardGhostProvider.Rejected(const AProposal: TAtlasGhostProposal);
begin
  // Wie Accepted.
end;

end.
