/// <summary>Gefaltete Bereiche je Datei, abgelesen aus den sichtbaren Zeilen des Editors.</summary>
/// <remarks>
/// Faltungen der Arbeitssitzung je Branch (#513): Die Open Tools API meldet gefaltete Bereiche nicht. Der Editor nennt
/// aber je sichtbarer Bildschirmzeile die Zeile der Datei; springt die Nummer, liegt dazwischen ein gefalteter Bereich,
/// und die Zeile vor dem Sprung ist seine erste. Außerhalb des sichtbaren Bereichs gilt, was zuletzt zu sehen war.
/// Ändert sich die Zeilenzahl, stimmen die Nummern nicht mehr: Dann zählt nur, was jetzt zu sehen ist.
/// Falten kann die IDE eine Datei erst, wenn sie zu sehen ist. Bis dahin merkt sich Expect, was eine wiederhergestellte
/// Sitzung vorgibt.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Folds;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Gemerkte Faltungen aller gesehenen Dateien.</summary>
  TAtlasBranchSessionFolds = class
  private type
    /// <summary>Faltungen einer Datei und ihre Zeilenzahl dabei.</summary>
    TKnown = record
      LineCount: Integer;
      Folds: TArray<Integer>;
    end;
  private
    FFiles: TDictionary<string, TKnown>;
    FExpected: TDictionary<string, TArray<Integer>>;
  public
    /// <summary>Noch keine Datei gesehen.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Die Datei AFileName hat ALineCount Zeilen und zeigt die Zeilen ARows (ab 1, von oben nach
    /// unten).</summary>
    procedure Seen(const AFileName: string; ALineCount: Integer; const ARows: TArray<Integer>);
    /// <summary>Erste Zeilen der gefalteten Bereiche von AFileName, aufsteigend; leer, wenn keine bekannt sind oder die
    /// Datei nicht mehr ALineCount Zeilen hat.</summary>
    function FoldsOf(const AFileName: string; ALineCount: Integer): TArray<Integer>;
    /// <summary>AFileName wurde mit einer Sitzung geöffnet, deren gefaltete Bereiche in den Zeilen AFolds beginnen. Bis
    /// Take gelten sie als Stand der Datei; ohne AFolds wartet nichts.</summary>
    procedure Expect(const AFileName: string; const AFolds: TArray<Integer>);
    /// <summary>Zeilen, an denen AFileName mit ihren ALineCount Zeilen noch zu falten ist, von unten nach oben: So
    /// kommen äußere Bereiche nach den inneren. Was schon gefaltet ist, fehlt. Danach wartet für die Datei nichts
    /// mehr.</summary>
    function Take(const AFileName: string; ALineCount: Integer): TArray<Integer>;
    /// <summary>Vergisst alles, was noch wartet.</summary>
    procedure ForgetExpected;
    /// <summary>Vergisst, was für andere Dateien als die offenen AOpen noch wartet.</summary>
    procedure KeepExpected(const AOpen: TArray<string>);
    /// <summary>Wartet eine Datei darauf, gefaltet zu werden?</summary>
    function Waiting: Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Arrays,
  Atlas.Text.PathKeys;

/// <summary>Schlüssel einer Datei ohne Groß-/Kleinschreibung.</summary>
function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

/// <summary>Zeigen ARows, was unter ALine steht (jede Zeile außer der letzten)?</summary>
function Decided(const ARows: TArray<Integer>; ALine: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(ARows) - 1 do
  begin
    if ARows[mIndex] = ALine then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasBranchSessionFolds }

constructor TAtlasBranchSessionFolds.Create;
begin
  inherited Create;
  FFiles := TDictionary<string, TKnown>.Create;
  FExpected := TDictionary<string, TArray<Integer>>.Create;
end;

destructor TAtlasBranchSessionFolds.Destroy;
begin
  FExpected.Free;
  FFiles.Free;
  inherited Destroy;
end;

procedure TAtlasBranchSessionFolds.Seen(const AFileName: string; ALineCount: Integer; const ARows: TArray<Integer>);
var
  mOld, mNew: TKnown;
  mIndex, mLine: Integer;
begin
  mNew.LineCount := ALineCount;
  mNew.Folds := nil;
  if FFiles.TryGetValue(KeyOf(AFileName), mOld) and (mOld.LineCount = ALineCount) then
  begin
    for mLine in mOld.Folds do
    begin
      if not Decided(ARows, mLine) then
      begin
        mNew.Folds := mNew.Folds + [mLine];
      end;
    end;
  end;
  for mIndex := 0 to High(ARows) - 1 do
  begin
    if ARows[mIndex + 1] > ARows[mIndex] + 1 then
    begin
      mNew.Folds := mNew.Folds + [ARows[mIndex]];
    end;
  end;
  TArray.Sort<Integer>(mNew.Folds);
  FFiles.AddOrSetValue(KeyOf(AFileName), mNew);
end;

function TAtlasBranchSessionFolds.FoldsOf(const AFileName: string; ALineCount: Integer): TArray<Integer>;
var
  mKnown: TKnown;
begin
  Result := nil;
  if FExpected.ContainsKey(KeyOf(AFileName)) then
  begin
    Result := Copy(FExpected[KeyOf(AFileName)]);
  end
  else if FFiles.TryGetValue(KeyOf(AFileName), mKnown) and (mKnown.LineCount = ALineCount) then
  begin
    Result := Copy(mKnown.Folds);
  end;
end;

procedure TAtlasBranchSessionFolds.Expect(const AFileName: string; const AFolds: TArray<Integer>);
begin
  FExpected.Remove(KeyOf(AFileName));
  if AFolds <> nil then
  begin
    FExpected.Add(KeyOf(AFileName), Copy(AFolds));
  end;
end;

function TAtlasBranchSessionFolds.Take(const AFileName: string; ALineCount: Integer): TArray<Integer>;
var
  mWanted, mFolded: TArray<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  if FExpected.TryGetValue(KeyOf(AFileName), mWanted) then
  begin
    FExpected.Remove(KeyOf(AFileName));
    mFolded := FoldsOf(AFileName, ALineCount);
    for mIndex := High(mWanted) downto 0 do
    begin
      if not TTextArrays.ContainsInteger(mFolded, mWanted[mIndex]) then
      begin
        Result := Result + [mWanted[mIndex]];
      end;
    end;
  end;
end;

procedure TAtlasBranchSessionFolds.ForgetExpected;
begin
  FExpected.Clear;
end;

procedure TAtlasBranchSessionFolds.KeepExpected(const AOpen: TArray<string>);
var
  mOpen: TDictionary<string, Boolean>;
  mName: string;
begin
  mOpen := TDictionary<string, Boolean>.Create;
  try
    for mName in AOpen do
    begin
      mOpen.AddOrSetValue(KeyOf(mName), True);
    end;
    for mName in FExpected.Keys.ToArray do
    begin
      if not mOpen.ContainsKey(mName) then
      begin
        FExpected.Remove(mName);
      end;
    end;
  finally
    mOpen.Free;
  end;
end;

function TAtlasBranchSessionFolds.Waiting: Boolean;
begin
  Result := FExpected.Count > 0;
end;

end.
