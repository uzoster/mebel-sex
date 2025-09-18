import mongoose from 'mongoose';
const schema = new mongoose.Schema({
  title: { uz:String, ru:String, en:String },
  slug: { type: String, unique: true, index: true },
  category: { type: mongoose.Schema.Types.ObjectId, ref:'Category' },
  price: Number,
  material: String,
  description: { uz:String, ru:String, en:String },
  images: [String]
},{timestamps:true});
export default mongoose.model('Product', schema);
