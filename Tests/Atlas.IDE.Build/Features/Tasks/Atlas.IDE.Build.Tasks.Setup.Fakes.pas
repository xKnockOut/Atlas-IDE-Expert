unit Atlas.IDE.Build.Tasks.Setup.Fakes;

// Fälschung des Dateisystems für die Tests der Projektaufgaben-Einrichtung (#2298): Dateien liegen im Speicher,
// Pfade ohne Groß-/Kleinschreibung; Schreiben lässt sich scheitern lassen.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Setup.Contract;

type
  TAtlasTaskSetupFake = class
  private
    FFiles: TDictionary<string, string>;
    /// <summary>Schreibweise des Pfads, wie er angelegt wurde.</summary>
    FNames: TDictionary<string, string>;
    FWrites: Integer;
    FFailWrites: Boolean;
    FUnreadable: TList<string>;
    function KeyOf(const APath: string): string;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Datei anlegen (Pfad mit PathDelim).</summary>
    procedure Add(const APath, AText: string);
    /// <summary>Datei, die es gibt, aber nicht lesbar ist.</summary>
    procedure AddUnreadable(const APath: string);
    function Has(const APath: string): Boolean;
    /// <summary>Text der Datei; '' ohne sie.</summary>
    function Text(const APath: string): string;
    /// <summary>Pfad mit / durch den Trenner des Betriebssystems unter ARoot.</summary>
    class function Path(const ARoot, ARelative: string): string; static;
    /// <summary>Wurzelordner ohne Laufwerk, auf jedem Betriebssystem gleich geschrieben.</summary>
    class function Root(const AName: string): string; static;
    function Files: TAtlasTaskSetupFiles;
    property Writes: Integer read FWrites;
    property FailWrites: Boolean read FFailWrites write FFailWrites;
  end;

implementation

uses
  System.StrUtils;

{ TAtlasTaskSetupFake }

constructor TAtlasTaskSetupFake.Create;
begin
  inherited Create;
  FFiles := TDictionary<string, string>.Create;
  FNames := TDictionary<string, string>.Create;
  FUnreadable := TList<string>.Create;
end;

destructor TAtlasTaskSetupFake.Destroy;
begin
  FUnreadable.Free;
  FNames.Free;
  FFiles.Free;
  inherited Destroy;
end;

function TAtlasTaskSetupFake.KeyOf(const APath: string): string;
begin
  Result := LowerCase(ExcludeTrailingPathDelimiter(APath));
end;

procedure TAtlasTaskSetupFake.Add(const APath, AText: string);
begin
  FNames.AddOrSetValue(KeyOf(APath), APath);
  FFiles.AddOrSetValue(KeyOf(APath), AText);
end;

procedure TAtlasTaskSetupFake.AddUnreadable(const APath: string);
begin
  FNames.AddOrSetValue(KeyOf(APath), APath);
  FFiles.AddOrSetValue(KeyOf(APath), '');
  FUnreadable.Add(KeyOf(APath));
end;

function TAtlasTaskSetupFake.Has(const APath: string): Boolean;
begin
  Result := FFiles.ContainsKey(KeyOf(APath));
end;

function TAtlasTaskSetupFake.Text(const APath: string): string;
begin
  if not FFiles.TryGetValue(KeyOf(APath), Result) then
  begin
    Result := '';
  end;
end;

class function TAtlasTaskSetupFake.Path(const ARoot, ARelative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + StringReplace(ARelative, '/', PathDelim, [rfReplaceAll]);
end;

class function TAtlasTaskSetupFake.Root(const AName: string): string;
begin
  Result := PathDelim + 'code' + PathDelim + AName;
end;

function TAtlasTaskSetupFake.Files: TAtlasTaskSetupFiles;
begin
  Result := Default(TAtlasTaskSetupFiles);
  Result.ListFiles :=
    function(const AFolder, AMask: string): TArray<string>
    var
      mKey: string;
      mPath: string;
      mFolder: string;
    begin
      Result := nil;
      mFolder := KeyOf(AFolder);
      for mKey in FFiles.Keys do
      begin
        mPath := ExtractFilePath(mKey);
        if SameText(ExcludeTrailingPathDelimiter(mPath), mFolder) and EndsText(Copy(AMask, 2, MaxInt), mKey) then
        begin
          Result := Result + [ExtractFileName(FNames[mKey])];
        end;
      end;
    end;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := FFiles.ContainsKey(KeyOf(AFileName)) and (FUnreadable.IndexOf(KeyOf(AFileName)) < 0);
      if Result then
      begin
        AText := FFiles[KeyOf(AFileName)];
      end;
    end;
  Result.WriteText :=
    function(const AFileName, AText: string; out AError: string): Boolean
    begin
      AError := '';
      Result := not FFailWrites;
      if Result then
      begin
        FNames.AddOrSetValue(KeyOf(AFileName), AFileName);
        FFiles.AddOrSetValue(KeyOf(AFileName), AText);
        Inc(FWrites);
      end
      else
      begin
        AError := 'Zugriff verweigert';
      end;
    end;
  Result.FileExists :=
    function(const AFileName: string): Boolean
    begin
      Result := FFiles.ContainsKey(KeyOf(AFileName));
    end;
end;

end.
