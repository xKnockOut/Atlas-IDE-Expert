unit Atlas.Tests.BackgroundFake;

// Testhilfe: Hintergrund von Hand. Die Arbeit wartet, bis der Test sie mit Step ausführt.

interface

uses
  System.SysUtils;

type
  /// <summary>Hintergrund, bei dem der Test bestimmt, wann die Arbeit läuft.</summary>
  TFakeBackground = class
  public
    /// <summary>Wartende Arbeit und ihr Ende im Hauptthread.</summary>
    Work, Done: TArray<TProc>;
    /// <summary>Startet nichts im Hintergrund.</summary>
    Refuse: Boolean;
    /// <summary>Reiht AWork und ADone ein.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Führt die älteste Arbeit samt Ende aus.</summary>
    procedure Step;
  end;

implementation

{ TFakeBackground }

function TFakeBackground.Run(const AWork, ADone: TProc): Boolean;
var
  mCount: Integer;
begin
  Result := not Refuse;
  if Result then
  begin
    mCount := Length(Work);
    SetLength(Work, mCount + 1);
    SetLength(Done, mCount + 1);
    Work[mCount] := AWork;
    Done[mCount] := ADone;
  end;
end;

procedure TFakeBackground.Step;
var
  mWork, mDone: TProc;
begin
  mWork := Work[0];
  mDone := Done[0];
  Delete(Work, 0, 1);
  Delete(Done, 0, 1);
  mWork();
  mDone();
end;

end.
