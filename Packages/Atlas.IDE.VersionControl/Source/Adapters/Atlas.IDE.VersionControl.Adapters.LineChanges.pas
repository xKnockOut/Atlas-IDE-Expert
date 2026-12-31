/// <summary>Änderungsmarken und Zeilenhistorie des Moduls für Base und Tracker (IAtlasLineChanges).</summary>
/// <remarks>
/// Die Änderungsmarken und die Zeilenhistorie des Moduls für Base und Tracker (IAtlasLineChanges aus
/// Atlas.IDE.Base.Foundation.LineChanges, #1905). Leitet an IAtlasLineMarks weiter; die Komposition meldet
/// den Adapter bei TAtlasLineChangeMarks an.</remarks>
unit Atlas.IDE.VersionControl.Adapters.LineChanges;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract;

type
  /// <summary>Die Marken für Base und Tracker (IAtlasLineChanges, #1905).</summary>
  TAtlasLineChangesAdapter = class(TInterfacedObject, IAtlasLineChanges)
  private
    FMarks: IAtlasLineMarks;
  public
    /// <summary>AMarks: die Marken im Editor.</summary>
    constructor Create(const AMarks: IAtlasLineMarks);
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure GoToChange(AForward: Boolean);
    /// <inheritdoc/>
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    /// <inheritdoc/>
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    /// <inheritdoc/>
    procedure RefreshBlameTip;
    /// <inheritdoc/>
    procedure HideBlameTip;
    /// <inheritdoc/>
    procedure BlameHooksChanged;
  end;

implementation

uses
  Atlas.IDE.Base.Core.LineChanges;

{ TAtlasLineChangesAdapter }

constructor TAtlasLineChangesAdapter.Create(const AMarks: IAtlasLineMarks);
begin
  inherited Create;
  FMarks := AMarks;
end;

function TAtlasLineChangesAdapter.Enabled: Boolean;
begin
  Result := FMarks.Enabled;
end;

procedure TAtlasLineChangesAdapter.GoToChange(AForward: Boolean);
begin
  FMarks.GoToChange(AForward);
end;

function TAtlasLineChangesAdapter.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  Result := FMarks.Snapshot(AFileName, AChanges, ALineCount);
end;

function TAtlasLineChangesAdapter.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  Result := FMarks.BlameAt(AWnd, AX, AY, ACommit);
end;

procedure TAtlasLineChangesAdapter.RefreshBlameTip;
begin
  FMarks.RefreshBlameTip;
end;

procedure TAtlasLineChangesAdapter.HideBlameTip;
begin
  FMarks.HideBlameTip;
end;

procedure TAtlasLineChangesAdapter.BlameHooksChanged;
begin
  FMarks.SetBlameHooks(TAtlasLineChangeMarks.BlameHooks);
end;

end.
