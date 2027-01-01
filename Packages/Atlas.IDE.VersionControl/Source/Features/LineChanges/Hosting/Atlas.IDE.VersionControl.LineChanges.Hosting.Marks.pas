/// <summary>Marken und Zeilenhistorie als IAtlasLineMarks über TAtlasIdeLineChanges.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Marks;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers;

type
  /// <summary>IAtlasLineMarks über die Marken der Shell. Base kann länger fragen, als sie laufen: Dann gibt es weder
  /// Änderungen noch eine Zeilenhistorie.</summary>
  TAtlasLineMarks = class(TInterfacedObject, IAtlasLineMarks)
  private
    /// <summary>Laufende Marken; nil ohne.</summary>
    FMarks: TFunc<TAtlasIdeLineChanges>;
  public
    /// <summary>AMarks: laufende Marken, nil ohne; wird jedes Mal gefragt.</summary>
    constructor Create(const AMarks: TFunc<TAtlasIdeLineChanges>);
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

{ TAtlasLineMarks }

constructor TAtlasLineMarks.Create(const AMarks: TFunc<TAtlasIdeLineChanges>);
begin
  inherited Create;
  FMarks := AMarks;
end;

function TAtlasLineMarks.Enabled: Boolean;
begin
  Result := TAtlasIdeLineChanges.Enabled;
end;

procedure TAtlasLineMarks.GoToChange(AForward: Boolean);
var
  mMarks: TAtlasIdeLineChanges;
begin
  mMarks := FMarks();
  if mMarks <> nil then
  begin
    mMarks.GoToChange(AForward);
  end;
end;

function TAtlasLineMarks.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
var
  mMarks: TAtlasIdeLineChanges;
begin
  AChanges := nil;
  ALineCount := 0;
  mMarks := FMarks();
  Result := (mMarks <> nil) and mMarks.Snapshot(AFileName, AChanges, ALineCount);
end;

function TAtlasLineMarks.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
var
  mMarks: TAtlasIdeLineChanges;
begin
  ACommit := Default(TAtlasBlameCommit);
  mMarks := FMarks();
  Result := (mMarks <> nil) and mMarks.BlameAt(AWnd, AX, AY, ACommit);
end;

procedure TAtlasLineMarks.RefreshBlameTip;
var
  mMarks: TAtlasIdeLineChanges;
begin
  mMarks := FMarks();
  if mMarks <> nil then
  begin
    mMarks.RefreshBlameTip;
  end;
end;

procedure TAtlasLineMarks.HideBlameTip;
var
  mMarks: TAtlasIdeLineChanges;
begin
  mMarks := FMarks();
  if mMarks <> nil then
  begin
    mMarks.HideBlameTip;
  end;
end;

procedure TAtlasLineMarks.SetBlameHooks(const AHooks: TAtlasBlameHooks);
var
  mMarks: TAtlasIdeLineChanges;
begin
  mMarks := FMarks();
  if mMarks <> nil then
  begin
    mMarks.SetBlameHooks(AHooks);
  end;
end;

end.
