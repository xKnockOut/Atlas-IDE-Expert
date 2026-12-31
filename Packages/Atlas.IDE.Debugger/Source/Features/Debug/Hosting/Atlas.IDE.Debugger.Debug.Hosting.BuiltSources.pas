/// <summary>Merkt sich, welcher Quelltext beim Start der Debug-Sitzung galt, und sagt, ob eine Datei seitdem geändert
/// wurde.</summary>
/// <remarks>
/// Quelltext beim Start der Debug-Sitzung (#3927): Wer am Halt Ausdrücke aus dem Quelltext auswertet, liest sonst nach
/// einer Änderung andere, als das Programm gerade prüft. Die IDE baut aus ihren Editoren, auch aus ungespeicherten;
/// deshalb zählt für Dateien, die beim Start ungespeichert waren, ihr Text, für alle anderen der Zeitpunkt, zu dem sie
/// gespeichert wurden. Wer nach dem Bauen ändert, speichert und das alte Programm ohne neuen Bau startet, wird nicht
/// erkannt. Ohne Open Tools API.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BuiltSources;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Quelltext beim Start der Debug-Sitzung.</summary>
  TAtlasBuiltSources = class
  private
    FStartedAt: TDateTime;
    /// <summary>Text der beim Start ungespeicherten Dateien; Schlüssel aus KeyOf.</summary>
    FTexts: TDictionary<string, string>;
    /// <summary>Schlüssel zu AFileName; Groß- und Kleinschreibung zählt nicht.</summary>
    class function KeyOf(const AFileName: string): string; static;
  public
    /// <summary>Ohne Sitzung.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Neue Sitzung um AAt; vergisst die Texte der vorigen.</summary>
    procedure Start(AAt: TDateTime);
    /// <summary>AFileName war beim Start ungespeichert und hatte den Inhalt AText.</summary>
    procedure Add(const AFileName, AText: string);
    /// <summary>Ist AText in AFileName noch der gebaute Quelltext? AModified: Der Editor hat ungespeicherte
    /// Änderungen. Wann die Datei gespeichert wurde, liest die Methode von der Platte.</summary>
    function Unchanged(const AFileName, AText: string; AModified: Boolean): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

{ TAtlasBuiltSources }

constructor TAtlasBuiltSources.Create;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
end;

destructor TAtlasBuiltSources.Destroy;
begin
  FreeAndNil(FTexts);
  inherited Destroy;
end;

class function TAtlasBuiltSources.KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

procedure TAtlasBuiltSources.Start(AAt: TDateTime);
begin
  FStartedAt := AAt;
  FTexts.Clear;
end;

procedure TAtlasBuiltSources.Add(const AFileName, AText: string);
begin
  FTexts.AddOrSetValue(KeyOf(AFileName), AText);
end;

function TAtlasBuiltSources.Unchanged(const AFileName, AText: string; AModified: Boolean): Boolean;
var
  mBuilt: string;
  mSavedAt: TDateTime;
begin
  if FTexts.TryGetValue(KeyOf(AFileName), mBuilt) then
  begin
    Result := AText = mBuilt;
  end
  else
  begin
    Result := not AModified and not (FileAge(AFileName, mSavedAt) and (mSavedAt > FStartedAt));
  end;
end;

end.
