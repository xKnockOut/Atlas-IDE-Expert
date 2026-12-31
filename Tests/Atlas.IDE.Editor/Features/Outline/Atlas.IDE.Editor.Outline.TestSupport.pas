unit Atlas.IDE.Editor.Outline.TestSupport;

// Gemeinsame Hilfe der Tests zu den geänderten Mitgliedern der Gliederung (#2576): Änderungsmarken eines Vergleichs,
// wie das Modul Versionsverwaltung sie liefert.

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges;

type
  /// <summary>Änderungsmarken mit einem festen Vergleich für eine Datei; alles andere bleibt ohne Wirkung.</summary>
  TFakeOutlineChanges = class(TInterfacedObject, IAtlasLineChangesLookup, IAtlasLineChanges)
  private
    FFileName: string;
    FChanges: TAtlasLineChangeList;
    FLineCount: Integer;
    FKnown: Boolean;
  public
    /// <summary>Vergleich von AOld nach ANew für AFileName ist fertig.</summary>
    procedure Compare(const AFileName, AOld, ANew: string);
    /// <summary>Kein Vergleich: Datei ohne Repository, Marken ausgeschaltet oder noch nicht geladen.</summary>
    procedure Forget;
    function Current: IAtlasLineChanges;
    function Enabled: Boolean;
    procedure GoToChange(AForward: Boolean);
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    procedure RefreshBlameTip;
    procedure HideBlameTip;
    procedure BlameHooksChanged;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges;

{ TFakeOutlineChanges }

procedure TFakeOutlineChanges.Compare(const AFileName, AOld, ANew: string);
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLines(ANew);
  FKnown := True;
  FFileName := AFileName;
  FLineCount := Length(mLines);
  FChanges := TAtlasLineChanges.Compute(TTextLines.SplitLines(AOld), mLines);
end;

procedure TFakeOutlineChanges.Forget;
begin
  FKnown := False;
end;

function TFakeOutlineChanges.Current: IAtlasLineChanges;
begin
  Result := Self;
end;

function TFakeOutlineChanges.Enabled: Boolean;
begin
  Result := True;
end;

procedure TFakeOutlineChanges.GoToChange(AForward: Boolean);
begin
  // Springt nicht.
end;

function TFakeOutlineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  AChanges := nil;
  ALineCount := 0;
  Result := FKnown and SameText(AFileName, FFileName);
  if Result then
  begin
    AChanges := FChanges;
    ALineCount := FLineCount;
  end;
end;

function TFakeOutlineChanges.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  ACommit := Default(TAtlasBlameCommit);
  Result := False;
end;

procedure TFakeOutlineChanges.RefreshBlameTip;
begin
  // Kein Hover.
end;

procedure TFakeOutlineChanges.HideBlameTip;
begin
  // Kein Hover.
end;

procedure TFakeOutlineChanges.BlameHooksChanged;
begin
  // Keine Zeilenhistorie.
end;

end.
