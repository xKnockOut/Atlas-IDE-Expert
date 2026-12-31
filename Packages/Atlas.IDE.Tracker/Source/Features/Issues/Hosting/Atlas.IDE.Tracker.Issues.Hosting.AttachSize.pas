/// <summary>Zielgröße eines Bildes für „An Issue anhängen“ nach issues.attach.maxImageWidth, ohne VCL.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.AttachSize;

interface

type
  /// <summary>Größe eines angehängten Bildes in Pixeln.</summary>
  TAtlasAttachImage = record
  public const
    cMinWidth = 320;
    cMaxWidth = 7680;
  public
    /// <summary>Breite höchstens AMaxWidth (auf cMinWidth..cMaxWidth begrenzt), Seitenverhältnis bleibt. True, wenn
    /// verkleinert werden muss.</summary>
    class function ScaledSize(AWidth, AHeight, AMaxWidth: Integer; out ANewWidth, ANewHeight: Integer): Boolean;
      static;
  end;

implementation

{ TAtlasAttachImage }

class function TAtlasAttachImage.ScaledSize(AWidth, AHeight, AMaxWidth: Integer; out ANewWidth,
  ANewHeight: Integer): Boolean;
var
  mMax: Integer;
begin
  ANewWidth := AWidth;
  ANewHeight := AHeight;
  mMax := AMaxWidth;
  if mMax < cMinWidth then
  begin
    mMax := cMinWidth;
  end;
  if mMax > cMaxWidth then
  begin
    mMax := cMaxWidth;
  end;
  Result := (AWidth > mMax) and (AHeight > 0);
  if not Result then
  begin
    Exit;
  end;
  ANewWidth := mMax;
  ANewHeight := Round(Int64(AHeight) * mMax / AWidth);
  if ANewHeight < 1 then
  begin
    ANewHeight := 1;
  end;
end;

end.
