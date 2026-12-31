/// <summary>Schreibt JSON in fester, lesbarer Form für SBOM-Dateien (#3613), damit gleicher Stand gleichen Text
/// ergibt.</summary>
/// <remarks>
/// Schreibt JSON in fester, lesbarer Form (#3613): zwei Leerzeichen je Ebene, Felder in der Reihenfolge, in der
/// sie gesetzt werden, Umlaute unverändert. Ohne System.JSON, damit das Ergebnis auf jedem System gleich ist und
/// ein zweiter Lauf mit gleichem Stand denselben Text liefert (SBOM-Dateien liegen in der
/// Versionsverwaltung).</remarks>
unit Atlas.Common.Sbom.Internals.JsonWriter;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TSbomJsonWriter = class
  private
    FText: TStringBuilder;
    FFirst: TList<Boolean>;
    /// <summary>Setzt vor jedem Wert außer dem ersten einer Ebene ein Komma und beginnt eine neue Zeile mit dem Einzug
    /// der Ebene; auf oberster Ebene nichts.</summary>
    procedure Separate;
    /// <summary>Trennt vom vorigen Wert und schreibt den Feldnamen mit Doppelpunkt; AName '' für Werte in einem
    /// Array.</summary>
    procedure Name(const AName: string);
    /// <summary>Einzug der aktuellen Ebene: zwei Leerzeichen je offenem Objekt oder Array.</summary>
    function Indent: string;
  public
    /// <summary>Leerer Schreiber; der Aufrufer beginnt mit OpenObject oder OpenArray.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beginnt ein Objekt; AName '' im Array und an der Wurzel.</summary>
    procedure OpenObject(const AName: string = '');
    /// <summary>Schließt das innerste offene Objekt; ein leeres Objekt bleibt als {} auf einer Zeile.</summary>
    procedure CloseObject;
    /// <summary>Öffnet ein Array, als Feld AName oder ohne Namen ('') als Element eines Arrays.</summary>
    procedure OpenArray(const AName: string = '');
    /// <summary>Schließt das innerste offene Array; ein leeres Array bleibt als [] auf einer Zeile.</summary>
    procedure CloseArray;
    /// <summary>Schreibt ein Textfeld, maskiert nach JSON; AName '' im Array.</summary>
    procedure Text(const AName, AValue: string);
    /// <summary>Schreibt ein ganzzahliges Feld; AName '' im Array.</summary>
    procedure Number(const AName: string; AValue: Integer);
    /// <summary>Schreibt ein Feld true bzw. false; AName '' im Array.</summary>
    procedure Flag(const AName: string; AValue: Boolean);
    /// <summary>Ein Text als Element eines Arrays.</summary>
    procedure Item(const AValue: string);
    /// <summary>Ein Array AName aus den Texten AValues.</summary>
    procedure Texts(const AName: string; const AValues: TArray<string>);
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

procedure TSbomJsonWriter.Texts(const AName: string; const AValues: TArray<string>);
var
  mValue: string;
begin
  OpenArray(AName);
  for mValue in AValues do
  begin
    Item(mValue);
  end;
  CloseArray;
end;

function TSbomJsonWriter.Json: string;
begin
  Result := FText.ToString + #10;
end;

end.
