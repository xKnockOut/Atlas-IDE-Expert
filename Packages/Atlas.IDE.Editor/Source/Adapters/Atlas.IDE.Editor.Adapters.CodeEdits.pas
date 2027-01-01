/// <summary>Änderungen am Code für die Editor-Funktionen über IAtlasCodeEdits aus Base.</summary>
/// <remarks>
/// Änderungen am Code für die Editor-Funktionen (#2929): übernimmt über IAtlasCodeEdits, das Base bereitstellt;
/// die Quelle kommt im Konstruktor, Atlas.IDE.Editor.Shell.Workbench hält die Verbindung und trennt sie beim Abbau.
/// Ohne Quelle ändert Apply nichts und meldet das als Fehler, CurrentText liefert '', Confirm False.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.CodeEdits;

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Adapters.Link;

type
  /// <summary>Änderungen am Code über Base; ohne Quelle meldet Apply cNotAvailable.</summary>
  TAtlasCodeEditsLink = class(TAtlasWorkbenchLink, IAtlasCodeEdits)
  public const
    /// <summary>Fehler von Apply ohne Quelle (Abbau läuft).</summary>
    cNotAvailable = 'not available';
  private
    FSource: IAtlasCodeEdits;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasCodeEdits);
    /// <inheritdoc/>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <inheritdoc/>
    function CurrentText(const AFileName: string): string;
    /// <inheritdoc/>
    procedure SyncOpenBuffers;
    /// <inheritdoc/>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
    /// <inheritdoc/>
    procedure Detach; override;
  end;

implementation

{ TAtlasCodeEditsLink }

constructor TAtlasCodeEditsLink.Create(const ASource: IAtlasCodeEdits);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasCodeEditsLink.Detach;
begin
  FSource := nil;
end;

function TAtlasCodeEditsLink.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  if FSource = nil then
  begin
    Result := Default(TAtlasWorkspaceEditResult);
    Result.Error := cNotAvailable;
    Exit;
  end;
  Result := FSource.Apply(AEdit, APolicy, AAction);
end;

function TAtlasCodeEditsLink.CurrentText(const AFileName: string): string;
begin
  Result := '';
  if FSource <> nil then
  begin
    Result := FSource.CurrentText(AFileName);
  end;
end;

procedure TAtlasCodeEditsLink.SyncOpenBuffers;
begin
  if FSource <> nil then
  begin
    FSource.SyncOpenBuffers;
  end;
end;

function TAtlasCodeEditsLink.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := (FSource <> nil) and FSource.Confirm(ATitle, AHint, AApply, AEdit);
end;

end.
