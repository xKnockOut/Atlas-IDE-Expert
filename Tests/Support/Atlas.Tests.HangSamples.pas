unit Atlas.Tests.HangSamples;

// Selbstgebaute, anonymisierte Beispiele für die Auswertung des Diagnosepakets (#3636): ein Protokoll atlas.log mit
// zwei Sitzungen und fünf Hängern, atlas-info.txt, der Abschnitt „Hänger“ des Berichts der Plugin-Zeiten, eine
// known-hangs.json und daraus ein Diagnosepaket als ZIP (Einträge unkomprimiert; das Deflate-Verfahren decken die
// Tests von Atlas.Text.ZipRead ab). Namen, Pfade und Fenstertitel kommen darin nicht vor.

interface

uses
  System.SysUtils;

type
  THangSamples = class
  public const
    /// <summary>Version von Atlas in AtlasInfo und in der letzten Sitzung von AtlasLog.</summary>
    cVersion = '2.4.0-rc.2';
  public
    /// <summary>Text mit Zeilenvorschub (#10) statt Zeilenende des Systems.</summary>
    class function Joined(const ALines: array of string): string; static;
    class function AtlasLog: string; static;
    class function AtlasInfo: string; static;
    /// <summary>Bericht der Plugin-Zeiten: ein Hänger, den das Protokoll schon hat, und einer, den nur er kennt.
    /// </summary>
    class function DiagnosisReport: string; static;
    /// <summary>known-hangs.json mit einer Ursache in Atlas (behoben in 2.4.0) und einer in der IDE.</summary>
    class function KnownJson: string; static;
    class function Utf8(const AText: string): TBytes; static;
    /// <summary>ZIP-Datei mit unkomprimierten Einträgen; ANames und AContents gleich lang.</summary>
    class function Zip(const ANames, AContents: array of string): TBytes; static;
    /// <summary>Diagnosepaket wie „Problem melden“ es schreibt.</summary>
    class function Package: TBytes; static;
  end;

implementation

class function THangSamples.Joined(const ALines: array of string): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in ALines do
  begin
    Result := Result + mLine + #10;
  end;
end;

class function THangSamples.AtlasLog: string;
begin
  Result := Joined([
    '2026-12-07 08:01:12.345 Atlas gestartet (' + cVersion + '), Stufe Normal, Grund None',
    '2026-12-07 08:15:40.100 Hänger 29600 ms um 08:15:40; Atlas: Unit-Beziehungen, 29600 ms; ' +
      'Fenster: Editorfenster; Code Insight bisher 4-mal, 210 ms',
    '    coreide290.bpl+1F00',
    '    … Atlas.IDE.Base370.bpl+3F1200',
    '      Atlas.IDE.Base370.bpl+3F1A40',
    '    Sitzung: 1 Hänger, längster 29600 ms, 1 mit Atlas',
    '2026-12-07 08:20:03.500 Hänger 1200 ms um 08:20:03; Fenster: Editorfenster',
    '    user32.dll+9A10',
    '    vclactnband290.bpl+2638C',
    '    Sitzung: 2 Hänger, längster 29600 ms, 1 mit Atlas',
    '2026-12-07 08:21:30.000 Hänger 900 ms um 08:21:30; Fenster: Editorfenster',
    '    user32.dll+9A10',
    '    vclactnband290.bpl+2638C',
    '    Sitzung: 3 Hänger, längster 29600 ms, 1 mit Atlas',
    '2026-12-07 08:30:00.250 Hänger 800 ms um 08:30:00; Atlas: Vervollständigung filtern, 800 ms',
    '    Atlas.IDE.Editor370.bpl+1234',
    '    coreide290.bpl+FF',
    '    Sitzung: 4 Hänger, längster 29600 ms, 2 mit Atlas',
    '2026-12-07 08:40:00.000 Hänger 700 ms um 08:40:00; Atlas: Gliederung aktualisieren, 700 ms',
    '    coreide290.bpl+FF',
    '    Sitzung: 5 Hänger, längster 29600 ms, 3 mit Atlas']);
end;

class function THangSamples.AtlasInfo: string;
begin
  Result := Joined([
    'Atlas ' + cVersion,
    'RAD Studio Delphi 13 (37.0)',
    'Windows 10.0.22631',
    'Plattform Win64',
    'Erstellt 2026-12-07 09:00',
    'Protokoll des Plugins anonym geschrieben']);
end;

class function THangSamples.DiagnosisReport: string;
begin
  Result := Joined([
    '## Plugin-Zeiten',
    '',
    'Messung seit 08:01:12, langsam ab 50 ms eigener Zeit, Hauptthread durch Atlas belegt: 3 % (Mittel der ' +
      'letzten 60 s).',
    '',
    '### Hänger (Einfrier-Wächter), neueste zuerst',
    '',
    '- 09:55:10.250: 650 ms, Suchen, Atlas beteiligt: True',
    '  - 2 Rahmen außerhalb von Atlas darüber',
    '  - `Atlas.IDE.Search370.bpl+77`',
    '- 08:15:40.100: 29600 ms, Unit-Beziehungen, Atlas beteiligt: True',
    '  - `Atlas.IDE.Base370.bpl+3F1200`',
    '',
    '### Weiteres']);
end;

class function THangSamples.KnownJson: string;
begin
  Result :=
    '{"format":1,"hangs":[' +
    '{"id":"unit-relations","activity":"Unit-Beziehungen","issue":3603,"fixedIn":"2.4.0",' +
    '"title":"Unit-Beziehungen legen alle Ebenen auf einmal an","titleEn":"Unit relations build all levels at once",' +
    '"explanation":"Das Ausklappen baute den ganzen Baum auf.",' +
    '"explanationEn":"Expanding built the whole tree."},' +
    '{"id":"ide-menu","origin":"ide","module":"vclactnband","title":"Offenes Menü der IDE",' +
    '"titleEn":"Open IDE menu","explanation":"Ein geöffnetes Menü hält die Nachrichtenschleife der IDE an; ' +
    'das zählt als Hänger, ohne dass etwas läuft.","explanationEn":"An open menu holds the message loop of the ' +
    'IDE; this counts as a hang although nothing runs."}]}';
end;

class function THangSamples.Utf8(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

type
  TZipBuilder = record
    Data: TBytes;
    Directory: TBytes;
    Count: Integer;
    procedure AddBytes(var ATarget: TBytes; const AItems: array of Byte);
    procedure AddWord(var ATarget: TBytes; AValue: Integer);
    procedure AddDWord(var ATarget: TBytes; AValue: Cardinal);
    procedure AddText(var ATarget: TBytes; const AText: TBytes);
    procedure AddEntry(const AName: string; const AContent: TBytes);
    function Finish: TBytes;
  end;

/// <summary>CRC-32 (Polynom EDB88320), bitweise.</summary>
function Crc32(const ABytes: TBytes): Cardinal;
var
  mByte: Byte;
  mBit: Integer;
begin
  Result := $FFFFFFFF;
  for mByte in ABytes do
  begin
    Result := Result xor mByte;
    for mBit := 1 to 8 do
    begin
      if (Result and 1) <> 0 then
      begin
        Result := (Result shr 1) xor $EDB88320;
      end
      else
      begin
        Result := Result shr 1;
      end;
    end;
  end;
  Result := not Result;
end;

procedure TZipBuilder.AddBytes(var ATarget: TBytes; const AItems: array of Byte);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AItems) do
  begin
    SetLength(ATarget, Length(ATarget) + 1);
    ATarget[High(ATarget)] := AItems[mIndex];
  end;
end;

procedure TZipBuilder.AddWord(var ATarget: TBytes; AValue: Integer);
begin
  AddBytes(ATarget, [Byte(AValue and $FF), Byte((AValue shr 8) and $FF)]);
end;

procedure TZipBuilder.AddDWord(var ATarget: TBytes; AValue: Cardinal);
begin
  AddWord(ATarget, Integer(AValue and $FFFF));
  AddWord(ATarget, Integer(AValue shr 16));
end;

procedure TZipBuilder.AddText(var ATarget: TBytes; const AText: TBytes);
var
  mStart: Integer;
begin
  mStart := Length(ATarget);
  SetLength(ATarget, mStart + Length(AText));
  if Length(AText) > 0 then
  begin
    Move(AText[0], ATarget[mStart], Length(AText));
  end;
end;

procedure TZipBuilder.AddEntry(const AName: string; const AContent: TBytes);
var
  mName: TBytes;
  mCrc: Cardinal;
  mOffset: Cardinal;
begin
  mName := TEncoding.UTF8.GetBytes(AName);
  mCrc := Crc32(AContent);
  mOffset := Cardinal(Length(Data));
  AddDWord(Data, $04034B50);
  AddWord(Data, 20);
  AddWord(Data, $0800);
  AddWord(Data, 0);
  AddDWord(Data, 0);
  AddDWord(Data, mCrc);
  AddDWord(Data, Cardinal(Length(AContent)));
  AddDWord(Data, Cardinal(Length(AContent)));
  AddWord(Data, Length(mName));
  AddWord(Data, 0);
  AddText(Data, mName);
  AddText(Data, AContent);
  AddDWord(Directory, $02014B50);
  AddWord(Directory, 20);
  AddWord(Directory, 20);
  AddWord(Directory, $0800);
  AddWord(Directory, 0);
  AddDWord(Directory, 0);
  AddDWord(Directory, mCrc);
  AddDWord(Directory, Cardinal(Length(AContent)));
  AddDWord(Directory, Cardinal(Length(AContent)));
  AddWord(Directory, Length(mName));
  AddWord(Directory, 0);
  AddWord(Directory, 0);
  AddWord(Directory, 0);
  AddWord(Directory, 0);
  AddDWord(Directory, 0);
  AddDWord(Directory, mOffset);
  AddText(Directory, mName);
  Inc(Count);
end;

function TZipBuilder.Finish: TBytes;
var
  mStart: Cardinal;
begin
  mStart := Cardinal(Length(Data));
  Result := Data;
  AddText(Result, Directory);
  AddDWord(Result, $06054B50);
  AddWord(Result, 0);
  AddWord(Result, 0);
  AddWord(Result, Count);
  AddWord(Result, Count);
  AddDWord(Result, Cardinal(Length(Directory)));
  AddDWord(Result, mStart);
  AddWord(Result, 0);
end;

class function THangSamples.Zip(const ANames, AContents: array of string): TBytes;
var
  mBuilder: TZipBuilder;
  mIndex: Integer;
begin
  mBuilder := Default(TZipBuilder);
  for mIndex := 0 to High(ANames) do
  begin
    mBuilder.AddEntry(ANames[mIndex], Utf8(AContents[mIndex]));
  end;
  Result := mBuilder.Finish;
end;

class function THangSamples.Package: TBytes;
begin
  Result := Zip(['plugin/atlas.log', 'server/diag-2026-12-07.log', 'atlas-info.txt', 'einstellungen.json',
    'atlas-diagnosemodus.txt'], [AtlasLog, '2026-12-07 08:01:13.000 Server gestartet' + #10, AtlasInfo,
    '{"diagnostics.log.names":false}', DiagnosisReport]);
end;

end.
