unit Demo.Main;

// Demo-Projekt des Selbsttests (#3638): Die Szenarien in Tests/Ide/Scenarios/smoke.json öffnen diese Datei und
// setzen den Cursor hinter bestimmte Texte (afterText). Texte hier nicht ändern, ohne die Szenarien nachzuziehen.

{$SCOPEDENUMS ON}

interface

type
  /// <summary>Farbe für das Szenario "Vervollständigung zeigt Werte einer Aufzählung".</summary>
  TDemoColor = (Red, Green, Blue);

  /// <summary>Punkt mit Abstand zu einem anderen Punkt.</summary>
  TDemoPoint = record
    X: Integer;
    Y: Integer;
    function Distance(const AOther: TDemoPoint): Double;
  end;

  /// <summary>Kleine Textwerkzeuge als statische Klassenfunktionen.</summary>
  TDemoText = class
  public
    class function Reverse(const AText: string): string; static;
    class function Shout(const AText: string): string; static;
  end;

/// <summary>Streckt AValue um AFactor und rundet auf ganze Zahlen, wenn ARound gesetzt ist.</summary>
function DemoScale(const AValue, AFactor: Double; ARound: Boolean): Double;

/// <summary>Führt das Demo aus.</summary>
procedure RunDemo;

implementation

uses
  System.Classes,
  System.SysUtils,
  Demo.Clean,
  Demo.Findings;

function TDemoPoint.Distance(const AOther: TDemoPoint): Double;
begin
  Result := Sqrt(Sqr(X - AOther.X) + Sqr(Y - AOther.Y));
end;

class function TDemoText.Reverse(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := Length(AText) downto 1 do
  begin
    Result := Result + AText[mIndex];
  end;
end;

class function TDemoText.Shout(const AText: string): string;
begin
  Result := UpperCase(AText) + '!';
end;

function DemoScale(const AValue, AFactor: Double; ARound: Boolean): Double;
begin
  Result := AValue * AFactor;
  if ARound then
  begin
    Result := Round(Result);
  end;
end;

procedure RunDemo;
var
  mList: TStringList;
  mPoint: TDemoPoint;
  mColor: TDemoColor;
  mScaled: Double;
begin
  mList := TStringList.Create;
  try
    mPoint.X := 3;
    mPoint.Y := 4;
    mColor := TDemoColor.Green;
    mScaled := DemoScale(1.5, 2.0, True);
    mList.Add(TDemoText.Reverse(IntToStr(Ord(mColor))));
    mList.Add(TDemoText.Shout(FloatToStr(mScaled + mPoint.Distance(mPoint), TFormatSettings.Invariant)));
    mList.Add(IntToStr(CountChar(mList.Text, 'a') + SumUp(1, 2, 3)));
    Writeln(mList.Text);
  finally
    mList.Free;
  end;
end;

end.
