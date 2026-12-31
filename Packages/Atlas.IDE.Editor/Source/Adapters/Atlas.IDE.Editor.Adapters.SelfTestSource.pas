/// <summary>Prüfpunkte des Moduls Editor für den Selbsttest und ihre Meldewege.</summary>
/// <remarks>
/// Prüfpunkte des Moduls Editor für den Selbsttest (#3638): was die Vervollständigung, der Hover und der
/// Parameter-Hint gerade zeigen. Die Ansichten melden ihren Stand über Publisher; die Quelle hält je Prüfpunkt den
/// letzten Wert und gibt ihn auf Anfrage zurück. Ohne das Modul Selbsttest kostet das einen Eintrag in der Registry
/// und je Anzeige einen Wertetausch. Nach Detach (Abmelden des Moduls, Modulregel 3) nimmt die Quelle nichts mehr an
/// und liefert „nicht bereit“. Nur im Hauptthread. Setzt IAtlasSelfTestSource von Base um, daher Adapters.</remarks>
unit Atlas.IDE.Editor.Adapters.SelfTestSource;

interface

uses
  Atlas.IDE.Base.Foundation.SelfTest;

const
  /// <summary>Einträge der offenen Vervollständigung in Anzeigereihenfolge (Liste).</summary>
  cProbeCompletionItems = 'completion.items';
  /// <summary>Text des offenen Hover-Tooltips: Deklaration, Doku und Befunde (Text).</summary>
  cProbeHoverText = 'hover.text';
  /// <summary>Ganze Signatur des offenen Parameter-Hints (Text).</summary>
  cProbeSignatureText = 'signature.text';
  /// <summary>Aktiver Parameter des offenen Parameter-Hints (Text).</summary>
  cProbeSignatureParameter = 'signature.parameter';

type
  /// <summary>Quelle des Moduls Editor samt den Meldewegen der Ansichten.</summary>
  IAtlasEditorSelfTestSource = interface(IAtlasSelfTestSource)
    ['{7B2F5C41-93AE-4D18-A6E0-5C3B1D9F8A27}']
    /// <summary>Meldeweg für den Prüfpunkt AId (eine der Konstanten oben); wirft bei einer unbekannten Kennung.
    /// Der Weg hält die Quelle am Leben.</summary>
    function Publisher(const AId: string): TAtlasSelfTestPublish;
    /// <summary>Neuer Wert von AId; ohne Wirkung nach Detach oder bei unbekannter Kennung.</summary>
    procedure Publish(const AId: string; const AValue: TAtlasSelfTestValue);
    /// <summary>Letzter gemeldeter Wert von AId; „nicht bereit“ ohne Meldung, nach Detach oder bei unbekannter
    /// Kennung.</summary>
    function ValueOf(const AId: string): TAtlasSelfTestValue;
    /// <summary>Lässt alle Werte fallen und nimmt nichts mehr an (Abmelden des Moduls).</summary>
    procedure Detach;
  end;

  /// <summary>Quelle der Prüfpunkte des Editors; hält den zuletzt gemeldeten Wert je Prüfpunkt.</summary>
  TAtlasEditorSelfTestSource = class(TInterfacedObject, IAtlasSelfTestSource, IAtlasEditorSelfTestSource)
  private
    FValues: TArray<TAtlasSelfTestValue>;
    FDetached: Boolean;
    /// <summary>Index des Prüfpunkts AId; -1 bei unbekannter Kennung.</summary>
    class function IndexOf(const AId: string): Integer; static;
    /// <summary>Leser für den Prüfpunkt AIndex: liefert dessen zuletzt gemeldeten Wert.</summary>
    function ReaderOf(AIndex: Integer): TAtlasSelfTestReader;
  public
    /// <summary>Quelle mit „nicht bereit“ für alle Prüfpunkte.</summary>
    constructor Create;
    { IAtlasSelfTestSource }
    /// <inheritdoc/>
    function Probes: TArray<TAtlasSelfTestProbe>;
    { IAtlasEditorSelfTestSource }
    /// <inheritdoc/>
    function Publisher(const AId: string): TAtlasSelfTestPublish;
    /// <inheritdoc/>
    procedure Publish(const AId: string; const AValue: TAtlasSelfTestValue);
    /// <inheritdoc/>
    function ValueOf(const AId: string): TAtlasSelfTestValue;
    /// <inheritdoc/>
    procedure Detach;
  end;

implementation

uses
  System.SysUtils;

const
  cUnknownProbe = 'Unknown self-test probe: %s';
  cProbeIds: array[0..3] of string = (cProbeCompletionItems, cProbeHoverText, cProbeSignatureText,
    cProbeSignatureParameter);
  cProbeCaptions: array[0..3] of string = ('Entries of the open completion list', 'Text of the open hover tip',
    'Signature in the open parameter hint', 'Active parameter in the open parameter hint');

{ TAtlasEditorSelfTestSource }

constructor TAtlasEditorSelfTestSource.Create;
begin
  inherited Create;
  SetLength(FValues, Length(cProbeIds));
end;

class function TAtlasEditorSelfTestSource.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(cProbeIds) do
  begin
    if SameText(cProbeIds[mIndex], AId) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

function TAtlasEditorSelfTestSource.ReaderOf(AIndex: Integer): TAtlasSelfTestReader;
var
  mSource: IAtlasEditorSelfTestSource;
  mId: string;
begin
  mSource := Self;
  mId := cProbeIds[AIndex];
  Result :=
    function(const AArgument: string): TAtlasSelfTestValue
    begin
      Result := mSource.ValueOf(mId);
    end;
end;

function TAtlasEditorSelfTestSource.Probes: TArray<TAtlasSelfTestProbe>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cProbeIds));
  for mIndex := 0 to High(cProbeIds) do
  begin
    Result[mIndex].Id := cProbeIds[mIndex];
    Result[mIndex].Caption := cProbeCaptions[mIndex];
    Result[mIndex].Read := ReaderOf(mIndex);
  end;
end;

function TAtlasEditorSelfTestSource.Publisher(const AId: string): TAtlasSelfTestPublish;
var
  mSource: IAtlasEditorSelfTestSource;
  mId: string;
begin
  if IndexOf(AId) < 0 then
  begin
    raise EArgumentException.CreateFmt(cUnknownProbe, [AId]);
  end;
  mSource := Self;
  mId := AId;
  Result :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      mSource.Publish(mId, AValue);
    end;
end;

procedure TAtlasEditorSelfTestSource.Publish(const AId: string; const AValue: TAtlasSelfTestValue);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  if FDetached or (mIndex < 0) then
  begin
    Exit;
  end;
  FValues[mIndex] := AValue;
end;

function TAtlasEditorSelfTestSource.ValueOf(const AId: string): TAtlasSelfTestValue;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasSelfTestValue);
  mIndex := IndexOf(AId);
  if FDetached or (mIndex < 0) then
  begin
    Exit;
  end;
  Result := FValues[mIndex];
end;

procedure TAtlasEditorSelfTestSource.Detach;
begin
  FDetached := True;
  FValues := nil;
  SetLength(FValues, Length(cProbeIds));
end;

end.
