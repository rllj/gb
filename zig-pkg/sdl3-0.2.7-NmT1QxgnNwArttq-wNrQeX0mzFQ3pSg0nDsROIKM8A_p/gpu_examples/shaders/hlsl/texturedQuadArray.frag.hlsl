Texture2DArray<float4> Texture : register(t0, space2);
SamplerState Sampler : register(s0, space2);

float4 main(float2 tex_coord : TEXCOORD0) : SV_Target0
{
	uint array_index = uint(int(tex_coord.y > 0.5f));
	return Texture.Sample(Sampler, float3(tex_coord, float(array_index)));
}
