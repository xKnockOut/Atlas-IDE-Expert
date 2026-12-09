unit Atlas.Common.Sbom.JsonWriter;

// Schreibt JSON in fester, lesbarer Form (#3613): zwei Leerzeichen je Ebene, Felder in der Reihenfolge, in der
// sie gesetzt werden, Umlaute unverändert. Ohne System.JSON, damit das Ergebnis auf jedem System gleich ist und
// ein zweiter Lauf mit gleichem Stand denselben Text liefert (SBOM-Dateien liegen in der Versionsverwaltung).

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TSbomJsonWriter = class
  private
    FText: TStringBuilder;
    FFirst: TList<Boolean>;
    procedure Separate;
    procedure Name(const AName: string);
    function Indent: string;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beginnt ein Objekt; AName '' im Array und an der Wurzel.</summary>
    procedure OpenObject(const AName: string = '');
    procedure CloseObject;
    procedure OpenArray(const AName: string = '');
    procedure CloseArray;
    procedure Text(const AName, AValue: string);
    procedure Number(const AName: string; AValue: Integer);
    procedure Flag(const AName: string; AValue: Boolean);
    /// <summary>Ein Text als Element eines Arrays.</summary>
    procedure Item(const AValue: string);
    /// <summary>Der geschriebene Text mit Zeilenende am Schluss (LF).</summary>
    function Json: string;
  end;

implementation

uses
  Atlas.Text.Json;

const
  cIndent = '  ';

{ TSbomJsonWriter }

constructor TSbomJsonWriter.Create;
begin
  inherited Create;
  FText := TStringBuilder.Create;
  FFirst := TList<Boolean>.Create;
end;

destructor TSbomJsonWriter.Destroy;
begin
  FFirst.Free;
  FText.Free;
  inherited;
end;

function TSbomJsonWriter.Indent: string;
var
  mLevel: Integer;
begin
  Result := '';
  for mLevel := 1 to FFirst.Count do
  begin
    Result := Result + cIndent;
  end;
end;

procedure TSbomJsonWriter.Separate;
begin
  if FFirst.Count = 0 then
  begin
    Exit;
  end;
  if not FFirst[FFirst.Count - 1] then
  begin
    FText.Append(',');
  end;
  FFirst[FFirst.Count - 1] := False;
  FText.Append(#10).Append(Indent);
end;

procedure TSbomJsonWriter.Name(const AName: string);
begin
  Separate;
  if AName <> '' then
  begin
    FText.Append(TJsonText.Quote(AName)).Append(': ');
  end;
end;

procedure TSbomJsonWriter.OpenObject(const AName: string);
begin
  Name(AName);
  FText.Append('{');
  FFirst.Add(True);
end;

procedure TSbomJsonWriter.CloseObject;
var
  mEmpty: Boolean;
begin
  mEmpty := FFirst[FFirst.Count - 1];
  FFirst.Delete(FFirst.Count - 1);
  if not mEmpty then
  begin
    FText.Append(#10).Append(Indent);
  end;
  FText.Append('}');
end;

procedure TSbomJsonWriter.OpenArray(const AName: string);
begin
  Name(AName);
  FText.Append('[');
  FFirst.Add(True);
end;

procedure TSbomJsonWriter.CloseArray;
var
  mEmpty: Boolean;
begin
  mEmpty := FFirst[FFirst.Count - 1];
  FFirst.Delete(FFirst.Count - 1);
  if not mEmpty then
  begin
    FText.Append(#10).Append(Indent);
  end;
  FText.Append(']');
end;

procedure TSbomJsonWriter.Text(const AName, AValue: string);
begin
  Name(AName);
  FText.Append(TJsonText.Quote(AValue));
end;

procedure TSbomJsonWriter.Number(const AName: string; AValue: Integer);
begin
  Name(AName);
  FText.Append(IntToStr(AValue));
end;

procedure TSbomJsonWriter.Flag(const AName: string; AValue: Boolean);
begin
  Name(AName);
  FText.Append(TJsonText.Bool(AValue));
end;

procedure TSbomJsonWriter.Item(const AValue: string);
begin
  Text('', AValue);
end;

function TSbomJsonWriter.Json: string;
begin
  Result := FText.ToString + #10;
end;

end.
