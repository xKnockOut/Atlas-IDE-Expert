/// <summary>Gefaltete Bereiche je Datei, abgelesen aus den sichtbaren Zeilen des Editors.</summary>
/// <remarks>
/// Faltungen der Arbeitssitzung je Branch (#513): Die Open Tools API meldet gefaltete Bereiche nicht. Der Editor nennt
/// aber je sichtbarer Bildschirmzeile die Zeile der Datei; springt die Nummer, liegt dazwischen ein gefalteter Bereich,
/// und die Zeile vor dem Sprung ist seine erste. Außerhalb des sichtbaren Bereichs gilt, was zuletzt zu sehen war.
/// Ändert sich die Zeilenzahl, stimmen die Nummern nicht mehr: Dann zählt nur, was jetzt zu sehen ist.</remarks>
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
  public
    /// <summary>Noch keine Datei gesehen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Die Datei AFileName hat ALineCount Zeilen und zeigt die Zeilen ARows (ab 1, von oben nach
    /// unten).</summary>
    procedure Seen(const AFileName: string; ALineCount: Integer; const ARows: TArray<Integer>);
    /// <summary>Erste Zeilen der gefalteten Bereiche von AFileName, aufsteigend; leer, wenn keine bekannt sind oder die
    /// Datei nicht mehr ALineCount Zeilen hat.</summary>
    function FoldsOf(const AFileName: string; ALineCount: Integer): TArray<Integer>;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Schlüssel einer Datei ohne Groß-/Kleinschreibung.</summary>
function KeyOf(const AFileName: string): string;
begin
  Result := AnsiUpperCase(AFileName);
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
end;

destructor TAtlasBranchSessionFolds.Destroy;
begin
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
  if FFiles.TryGetValue(KeyOf(AFileName), mKnown) and (mKnown.LineCount = ALineCount) then
  begin
    Result := Copy(mKnown.Folds);
  end;
end;

end.
