/// <summary>Marken und Zeilenhistorie als IAtlasLineMarks über TAtlasIdeLineChanges.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Marks;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract;

type
  /// <summary>IAtlasLineMarks über TAtlasIdeLineChanges; ohne Zustand.</summary>
  TAtlasLineMarks = class(TInterfacedObject, IAtlasLineMarks)
  public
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
    procedure SetBlameHooks(const AHooks: TAtlasBlameHooks);
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers;

{ TAtlasLineMarks }

function TAtlasLineMarks.Enabled: Boolean;
begin
  Result := TAtlasIdeLineChanges.Enabled;
end;

procedure TAtlasLineMarks.GoToChange(AForward: Boolean);
begin
  TAtlasIdeLineChanges.GoToChange(AForward);
end;

function TAtlasLineMarks.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  Result := TAtlasIdeLineChanges.Snapshot(AFileName, AChanges, ALineCount);
end;

function TAtlasLineMarks.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  Result := TAtlasIdeLineChanges.BlameAt(AWnd, AX, AY, ACommit);
end;

procedure TAtlasLineMarks.RefreshBlameTip;
begin
  TAtlasIdeLineChanges.RefreshBlameTip;
end;

procedure TAtlasLineMarks.HideBlameTip;
begin
  TAtlasIdeLineChanges.HideBlameTip;
end;

procedure TAtlasLineMarks.SetBlameHooks(const AHooks: TAtlasBlameHooks);
begin
  TAtlasIdeLineChanges.SetBlameHooks(AHooks);
end;

end.
