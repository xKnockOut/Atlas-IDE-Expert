/// <summary>Werte eines Registry-Schlüssels und Zugriff auf die Registry.</summary>
/// <remarks>
/// Die Sicherung des Layouts der Willkommensseite der IDE (Atlas.IDE.Welcome.Core.RegistryBackup) kennt Windows nicht:
/// Den Zugriff setzt Atlas.IDE.Welcome.Adapters.Registry um.</remarks>
unit Atlas.IDE.Welcome.Foundation.Registry;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>REG_SZ, REG_EXPAND_SZ, REG_MULTI_SZ, REG_DWORD, REG_QWORD, REG_BINARY.</summary>
  TAtlasRegKind = (Text, ExpandText, MultiText, Number, Number64, Binary);
{$SCOPEDENUMS OFF}

  TAtlasRegValue = record
    Name: string;
    Kind: TAtlasRegKind;
    /// <summary>Text; Zahlen dezimal; Binärdaten als Hex ohne Trenner.</summary>
    Data: string;
    /// <summary>Nur MultiText.</summary>
    Lines: TArray<string>;
    /// <summary>Registry-Wert mit Name, Art und Daten, ohne Zeilen.</summary>
    class function Create(const AName: string; AKind: TAtlasRegKind; const AData: string): TAtlasRegValue; static;
    /// <summary>Gleicher Name (Groß/klein egal), gleiche Art, gleiche Daten und Zeilen?</summary>
    class function Same(const ALeft, ARight: TAtlasRegValue): Boolean; static;
  end;

  /// <summary>Ein Registry-Schlüssel mit seinen Werten, ohne Unterschlüssel.</summary>
  TAtlasRegNode = record
    /// <summary>Pfad unter dem gelesenen Schlüssel, Teile mit „\“; '' ist der Schlüssel selbst.</summary>
    Path: string;
    Values: TArray<TAtlasRegValue>;
  end;

  /// <summary>Ein Schlüssel samt Unterschlüsseln: der Schlüssel selbst zuerst, jeder Unterschlüssel nach seinem
  /// übergeordneten.</summary>
  TAtlasRegNodes = TArray<TAtlasRegNode>;

  /// <summary>Zugriff auf die Registry (HKCU) für die Sicherung des Layouts der Willkommensseite der IDE.</summary>
  IAtlasRegistryAccess = interface
    ['{1E0726E5-4259-4FB4-AA7A-3A1870655C39}']
    /// <summary>Schlüssel unter APath (relativ zu HKCU) samt Unterschlüsseln; leer, wenn er fehlt.</summary>
    function Read(const APath: string): TAtlasRegNodes;
    /// <summary>Ersetzt den Schlüssel unter APath vollständig durch ANodes; leer löscht ihn.</summary>
    procedure Replace(const APath: string; const ANodes: TAtlasRegNodes);
  end;

implementation

uses
  System.SysUtils;

{ TAtlasRegValue }

class function TAtlasRegValue.Create(const AName: string; AKind: TAtlasRegKind; const AData: string): TAtlasRegValue;
begin
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Data := AData;
  Result.Lines := nil;
end;

class function TAtlasRegValue.Same(const ALeft, ARight: TAtlasRegValue): Boolean;
var
  mIndex: Integer;
begin
  Result := SameText(ALeft.Name, ARight.Name) and (ALeft.Kind = ARight.Kind) and (ALeft.Data = ARight.Data) and
    (Length(ALeft.Lines) = Length(ARight.Lines));
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ALeft.Lines) do
  begin
    if ALeft.Lines[mIndex] <> ARight.Lines[mIndex] then
    begin
      Exit(False);
    end;
  end;
end;

end.
