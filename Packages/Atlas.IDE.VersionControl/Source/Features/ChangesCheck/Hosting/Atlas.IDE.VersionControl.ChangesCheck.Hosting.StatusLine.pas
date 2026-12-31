/// <summary>Zeile der Prüfung der Änderungen im Atlas-Statusfeld (#2585): Fortschritt, „✓ Änderungen sauber“ oder die
/// Zahl der Befunde.</summary>
/// <remarks>Steht nur da, solange geprüft wird oder ein Ergebnis gilt. Befunde nennt auch das Statusfeld neben „Atlas“;
/// Fortschritt und „sauber“ stehen nur in der Zeile. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.StatusLine;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

type
  /// <summary>Statuszeile „Änderungen“.</summary>
  TAtlasChangesCheckStatusLine = class(TInterfacedObject, IAtlasChangesCheckStatusLine)
  public const
    /// <summary>Kennung der Zeile, für statusField.hidden.</summary>
    cStatusId = 'atlas.vcs.changes';
    /// <summary>Reihenfolge im Statusfeld.</summary>
    cStatusOrder = 35;
  private
    FLine: TAtlasOptionalStatusLine;
  public
    /// <summary>Noch keine Zeile in ARegistry; AAction gilt für den Klick auf sie.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AAction: TProc);
    /// <summary>Meldet die Zeile ab.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Show(const AStatus: TAtlasChangesCheckStatus);
  end;

implementation

uses
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

/// <summary>Text der Zeile zu AStatus.</summary>
function TextOf(const AStatus: TAtlasChangesCheckStatus): string;
begin
  case AStatus.State of
    TAtlasChangesCheckState.WaitingForServer:
      Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.StatusWaitServer);
    TAtlasChangesCheckState.WaitingForIndex:
      Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.StatusWaitIndex);
    TAtlasChangesCheckState.Clean:
      Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.StatusClean);
    TAtlasChangesCheckState.Findings:
      begin
        Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.StatusFindingMany, [AStatus.Findings]);
        if AStatus.Findings = 1 then
        begin
          Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.StatusFindingOne, [AStatus.Findings]);
        end;
      end;
  else
    Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.StatusStart);
    if AStatus.Total > 0 then
    begin
      Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.StatusRunning,
        [AStatus.Position, AStatus.Total]);
    end;
  end;
end;

{ TAtlasChangesCheckStatusLine }

constructor TAtlasChangesCheckStatusLine.Create(const ARegistry: IAtlasStatusRegistry; const AAction: TProc);
begin
  inherited Create;
  FLine := TAtlasOptionalStatusLine.Create(ARegistry, cStatusId, cStatusOrder, AAction);
end;

destructor TAtlasChangesCheckStatusLine.Destroy;
begin
  FLine.Free;
  inherited Destroy;
end;

procedure TAtlasChangesCheckStatusLine.Show(const AStatus: TAtlasChangesCheckStatus);
const
  cFindings: array[Boolean] of TAtlasStatusState = (TAtlasStatusState.Yellow, TAtlasStatusState.Red);
var
  mText: string;
begin
  mText := TextOf(AStatus);
  case AStatus.State of
    TAtlasChangesCheckState.Idle:
      FLine.Hide;
    TAtlasChangesCheckState.Clean:
      FLine.Show(mText, TAtlasStatusState.Green, '');
    TAtlasChangesCheckState.Findings:
      FLine.Show(mText, cFindings[AStatus.HasErrors], mText);
  else
    FLine.Show(mText, TAtlasStatusState.Neutral, '');
  end;
end;

end.
