/// <summary>Auswahlliste „Tests wählen“: Zeilen, Suche und Mehrfachauswahl, die Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Tests nach Namen wählen (#2644, IAtlasTestCatalog.Pick): Der Ablauf liest die Namen und Stände, das Fenster zeigt
/// sie und hält die Auswahl hier fest. Gewählte Namen, die in keiner Zeile stehen (Test umbenannt oder Testprojekt
/// nicht offen), bleiben gewählt: Das Fenster zeigt sie nicht und löst sie deshalb auch nicht. Sind die Testunits noch
/// nicht gelesen, öffnet das Fenster ohne Zeilen und fragt sie über Load ab, bis sie da sind.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.PickTests;

interface

uses
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Zeile der Auswahl: ein Test mit seinem letzten Stand.</summary>
  TAtlasTestPickRow = record
    /// <summary>Unit.Fixture.Methode.</summary>
    FullName: string;
    UnitName: string;
    /// <summary>Fixture.Methode.</summary>
    Test: string;
    State: TAtlasNamedTestState;
    /// <summary>Zeile zum vollen Namen AFullName mit dem Stand AState.</summary>
    class function Make(const AFullName: string; AState: TAtlasNamedTestState): TAtlasTestPickRow; static;
  end;

  /// <summary>Zeilen der Auswahl holen; False, solange die Testunits noch gelesen werden.</summary>
  TAtlasTestPickLoad = reference to function(out ARows: TArray<TAtlasTestPickRow>): Boolean;

  /// <summary>Liste der Auswahl.</summary>
  TAtlasTestPickList = record
    /// <summary>Wofür die Tests gewählt werden, z. B. der Wortlaut des Punkts einer Checkliste.</summary>
    Caption: string;
    Rows: TArray<TAtlasTestPickRow>;
    /// <summary>Holt die Zeilen, die noch fehlen; nil, wenn Rows vollständig ist.</summary>
    Load: TAtlasTestPickLoad;
    /// <summary>Volle Namen der gewählten Tests in der Reihenfolge der Wahl.</summary>
    Chosen: TArray<string>;
    /// <summary>Ist der Test AFullName gewählt?</summary>
    function IsChosen(const AFullName: string): Boolean;
    /// <summary>Test AFullName wählen (AChosen) bzw. abwählen.</summary>
    procedure Choose(const AFullName: string; AChosen: Boolean);
    /// <summary>Indizes der Zeilen, deren Name jedes Wort aus AFilter enthält: gewählte zuerst, höchstens AMax.
    /// ATotal ist die Zahl aller Treffer.</summary>
    function Shown(const AFilter: string; AMax: Integer; out ATotal: Integer): TArray<Integer>;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Position des Tests AFullName in ANames; -1 ohne.</summary>
function IndexOfName(const ANames: TArray<string>; const AFullName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ANames) do
  begin
    if SameText(ANames[mIndex], AFullName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Enthält AName (klein) jedes Wort aus AWords (klein)?</summary>
function HasWords(const AName: string; const AWords: TArray<string>): Boolean;
var
  mWord: string;
begin
  Result := True;
  for mWord in AWords do
  begin
    Result := Result and (Pos(mWord, AName) > 0);
  end;
end;

{ TAtlasTestPickRow }

class function TAtlasTestPickRow.Make(const AFullName: string; AState: TAtlasNamedTestState): TAtlasTestPickRow;
var
  mSplit: Integer;
begin
  Result := Default(TAtlasTestPickRow);
  Result.FullName := AFullName;
  Result.State := AState;
  // Unit-Namen haben selbst Punkte: Fixture und Methode sind die letzten beiden Teile.
  mSplit := AFullName.LastIndexOf('.');
  if mSplit > 0 then
  begin
    mSplit := AFullName.LastIndexOf('.', mSplit - 1);
  end;
  Result.UnitName := Copy(AFullName, 1, mSplit);
  Result.Test := Copy(AFullName, mSplit + 2, MaxInt);
end;

{ TAtlasTestPickList }

function TAtlasTestPickList.IsChosen(const AFullName: string): Boolean;
begin
  Result := IndexOfName(Chosen, AFullName) >= 0;
end;

procedure TAtlasTestPickList.Choose(const AFullName: string; AChosen: Boolean);
var
  mIndex: Integer;
begin
  mIndex := IndexOfName(Chosen, AFullName);
  if AChosen and (mIndex < 0) then
  begin
    Chosen := Chosen + [AFullName];
  end
  else if not AChosen and (mIndex >= 0) then
  begin
    Delete(Chosen, mIndex, 1);
  end;
end;

function TAtlasTestPickList.Shown(const AFilter: string; AMax: Integer; out ATotal: Integer): TArray<Integer>;
var
  mWords: TArray<string>;
  mOthers: TArray<Integer>;
  mIndex, mFirst, mSecond: Integer;
begin
  mWords := AnsiLowerCase(AFilter).Split([' '], TStringSplitOptions.ExcludeEmpty);
  // Zwei Listen in einem Durchgang: gewählte vorn, die übrigen dahinter.
  Result := nil;
  SetLength(Result, Length(Rows));
  mOthers := nil;
  SetLength(mOthers, Length(Rows));
  mFirst := 0;
  mSecond := 0;
  for mIndex := 0 to High(Rows) do
  begin
    if not HasWords(AnsiLowerCase(Rows[mIndex].FullName), mWords) then
    begin
      Continue;
    end;
    if IsChosen(Rows[mIndex].FullName) then
    begin
      Result[mFirst] := mIndex;
      Inc(mFirst);
    end
    else
    begin
      mOthers[mSecond] := mIndex;
      Inc(mSecond);
    end;
  end;
  ATotal := mFirst + mSecond;
  SetLength(Result, mFirst);
  SetLength(mOthers, mSecond);
  Result := Copy(Result + mOthers, 0, AMax);
end;

end.
